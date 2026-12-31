--!strict
-- Swarm motoru: mob havuzu, sabit adımlı sunucu döngüsü (varsayılan 15 Hz), dalga doğuşu,
-- mob hareketi ve temas hasarı. İçerik modüllerine verilen Context burada doldurulur.
--
-- Hasar (stat çarpanı + krit) ve mermiler (F1-6) de burada: silahlar her tick ateşler,
-- mermiler sunucuda simüle edilir, istemciye sadece görsel gider.
--
-- Bosslar da havuzdaki düz moblardır (Config.Units); yapay zekâları Swarm/BossRunner'da.
-- Run'ın ne zaman başlayıp bittiğine MatchService karar verir.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local Behaviors = require(ServerScriptService.Server.Core.Behaviors)
local Content = require(ServerScriptService.Server.Core.Content)
local PlayerAttack = require(ServerScriptService.Server.Core.PlayerAttack)
local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)
local WeaponMastery = require(ServerScriptService.Server.Core.WeaponMastery)
local BossRunner = require(ServerScriptService.Server.Swarm.BossRunner)
local MobSlow = require(ServerScriptService.Server.Core.MobSlow)
local MobStatus = require(ServerScriptService.Server.Core.MobStatus)
local SoulRuntime = require(ServerScriptService.Server.Core.SoulRuntime)
local SoulSound = require(ServerScriptService.Server.Core.SoulSound)
local PlayerDash = require(ServerScriptService.Server.Core.PlayerDash)
local PlayerSpeed = require(ServerScriptService.Server.Core.PlayerSpeed)
local Allies = require(ServerScriptService.Server.Swarm.Allies)
local MobPool = require(ServerScriptService.Server.Swarm.MobPool)
local MobReplicator = require(ServerScriptService.Server.Net.MobReplicator)
local ProjectileReplicator = require(ServerScriptService.Server.Net.ProjectileReplicator)
local DamageReplicator = require(ServerScriptService.Server.Net.DamageReplicator)
local EnemyProjectiles = require(ServerScriptService.Server.Swarm.EnemyProjectiles)
local ProjectileSystem = require(ServerScriptService.Server.Swarm.ProjectileSystem)
local SpatialGrid = require(ServerScriptService.Server.Swarm.SpatialGrid)
local WaveDirector = require(ServerScriptService.Server.Swarm.WaveDirector)
local XpOrbs = require(ServerScriptService.Server.Swarm.XpOrbs)

local SETTINGS = Config.Swarm
local UNITS = Config.Units
local BOSSES = Config.Bosses
local SCALING = SETTINGS.PlayerScaling
local STEP = 1 / SETTINGS.TickRate
local PLAYER_RADIUS = 1 -- karakter gövdesinin yaklaşık yarıçapı (stud)
local MAX_STEPS_PER_FRAME = 3 -- sunucu takılırsa bir karede en fazla bu kadar tick yetiştir

export type KilledCallback = (mob: Types.Mob, source: Types.DamageSource) -> ()
export type XpCallback = (amount: number, collector: Player) -> ()
export type RunCallback = (running: boolean) -> ()
export type StatsProvider = (player: Player) -> Types.Stats
export type WeaponProvider = (player: Player) -> string?
-- Kuşanılan Soul ve Tier'ı (yoksa nil). Sıcak döngüde çağrılır: sadece tablo okumalı.
export type SoulProvider = (player: Player) -> (string?, number)
export type ReviveProvider = (owner: Player, health: number, protection: number) -> "Revived" | "NoneDead" | "Solo"

export type Perf = {
	ActiveMobs: number,
	ActiveProjectiles: number,
	TickAvgMs: number,
	TickMaxMs: number,
	Ticks: number,
	Reused: number,
	Spawned: number,
	BytesSent: number, -- pencere boyunca bir oyuncuya giden ham bayt
}

local SwarmService = {
	Name = "SwarmService",
	Running = false,
	Paused = false, -- seviye atlama ekranında tüm run durur (mob, mermi, silah, orb, dalga zamanı)
}

-- Run durumu ------------------------------------------------------------------------
local pool = MobPool.new(SETTINGS.MaxMobs)
local grid = SpatialGrid.new(SETTINGS.GridCellSize)
local projectiles = ProjectileSystem.new(SETTINGS.MaxProjectiles)
local ENEMY_PROJECTILE_CAPACITY = 64 -- aynı anda uçan mob mermisi üst sınırı
local enemyShots = EnemyProjectiles.new(ENEMY_PROJECTILE_CAPACITY)
local loadouts: { [Player]: { WeaponBase.Weapon } } = {}
local orbs = XpOrbs.new(Config.Progression.MaxOrbs)
local xpCallbacks: { XpCallback } = {}
local runCallbacks: { RunCallback } = {}
local statsProvider: StatsProvider? = nil
local startingWeaponProvider: WeaponProvider? = nil
local soulProvider: SoulProvider? = nil
-- Soul yetenekleri: Q ("Skill") ve ulti ("Ultimate"). Tuş isteği kuyruğa girer, tick'te çalışır.
type SoulSlot = "Skill" | "Ultimate"
local SOUL_SLOTS: { SoulSlot } = { "Skill", "Ultimate" }
local SOUL_PASSIVE_STEP = 0.5 -- sn; pasif bu aralıkla çalışır
local soulCooldowns: { [SoulSlot]: { [Player]: number } } = { Skill = {}, Ultimate = {} } -- hazır olmasına kalan süre
local shownCooldowns: { [SoulSlot]: { [Player]: number } } = { Skill = {}, Ultimate = {} } -- istemciye yazılan tam saniye
local soulRequests: { [SoulSlot]: { [Player]: boolean } } = { Skill = {}, Ultimate = {} }
local soulUsed: { [SoulSlot]: { [number]: boolean } } = { Skill = {}, Ultimate = {} } -- OncePerRun; UserId ile: çıkıp giren yeniden kullanamaz
local soulPassiveElapsed = 0
local buffHandler: SoulRuntime.BuffHandler? = nil -- süreli stat bonuslarını StatService uygular
local soulRuntime = SoulRuntime.new(function(player: Player): (string?, number)
	local provider = soulProvider
	if provider then
		return provider(player)
	end
	return nil, 1
end, function(player, id, bonuses)
	if buffHandler then
		buffHandler(player, id, bonuses)
	end
end)
local mobStatus = MobStatus.new()
-- Emici kalkan (Soul yetenekleri): kalan miktar ve bittiği run anı. Oyuncunun "SoulShield" niteliği istemci için.
local absorbShields: { [Player]: { Amount: number, Until: number } } = {}
local reviveProvider: ReviveProvider? = nil
local shownRunTime = -1 -- istemciye yazılan son run saniyesi (HUD)
local soulSources: { [Player]: Types.DamageSource } = {}
local soulActivations = 0 -- test/ölçüm için toplam yetenek çalışması
-- Canlı bosslar (en fazla birkaç) ve istemciye son yayınlanan boss can oranı.
local activeBosses: { Types.Mob } = {}
-- Zorluk modu çarpanları (MatchService run başında kurar; varsayılan Normal = 1).
local difficultyHealth, difficultyDamage, difficultyBossDamage, difficultyBossHealth = 1, 1, 1, 1
local difficultyId = "Normal" -- dalga tablosundaki zorluğa özel bosslar için (BossSpawn.Difficulties)
-- Endless Night çarpanları (MatchService dalga ilerledikçe kurar; normal run'da 1).
local endlessHealth, endlessDamage, endlessRate = 1, 1, 1
local xpScale = 1 -- Endless Night: Config/EndlessNight XpScale (0 = XP yok)
local publishedBossHealth = -1
local publishedBossMaxHealth = 0
local frozenRoots: { BasePart } = {}
-- Duraklama sebepleri ("Main": seviye atlama, yenilgi ekranı; "Cinematic": boss sinematiği). Run, en az
-- bir sebep varken durur; her sebep sadece kendini kaldırır (sinematik biterken kart ekranı açık kalabilir).
local pauseReasons: { [string]: boolean } = {}
-- Boss sinematiği (Config/BossCinematics): sürerken run durur, bitince bekleyen geri çağrılar çalışır.
local CINEMATICS = Config.BossCinematics
local cinematicSeq = 0
local cinematicToken = 0
local cinematicEndedCallbacks: { () -> () } = {}
-- Bu run'da ölen oyuncular: izleyicidir (silah ateşlemez, mob hedeflemez, kart almaz, yeniden
-- doğmaz). Diriltme Revive ile geri alır. Run başlayınca/bitince sıfırlanır.
-- İstemci için oyuncunun "OutOfRun" niteliği de yazılır (izleyici ekranı).
local outOfRun: { [Player]: boolean } = {}
-- Kalkan (dirilme, arenaya konma): bu ana kadar (os.clock) oyuncu hasar almaz. ForceField sadece
-- görsel; hasarı kesen bu tablo (ForceField karakter yenilenince ya da istemci tarafında kaybolabilir).
local shieldUntil: { [Player]: number } = {}
-- Duraklarken sürenlerin kalan süresi (sn): oyun sürünce kaldığı yerden devam eder.
local pausedShields: { [Player]: number } = {}
-- Can çalma sınırı: oyuncu başına 1 sn'lik pencerede iyileşen miktar. Silahın can çalması
-- (DamageSource.LifeStealPerSecond) ve LifeSteal statı (StatRules.LifeStealPerSecond) ayrı sayılır.
type HealWindows = { [Player]: { Start: number, Healed: number } }
local weaponLifeSteal: HealWindows = setmetatable({}, { __mode = "k" }) :: any
local statLifeSteal: HealWindows = setmetatable({}, { __mode = "k" }) :: any
local REFLECT_SOURCE = "passive_damage_reflect"
local reflectHits = {} -- yansıtma hedefleri (tekrar kullanılır)

-- Oyuncuyu iyileştirir (MaxHealth'i geçmez, ölüyü diriltmez). Gerçek iyileşen miktarı döner.
local function healPlayer(player: Player, amount: number): number
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.Health <= 0 or amount <= 0 then
		return 0
	end
	local healed = math.min(amount, humanoid.MaxHealth - humanoid.Health)
	if healed > 0 then
		humanoid.Health += healed
	end
	return math.max(healed, 0)
end

local function clearAbsorb(player: Player)
	absorbShields[player] = nil
	player:SetAttribute("SoulShield", nil)
end

local function lifeSteal(windows: HealWindows, player: Player, amount: number, perSecond: number?)
	if perSecond then
		local now = os.clock()
		local window = windows[player]
		if window == nil or now - window.Start >= 1 then
			window = { Start = now, Healed = 0 }
			windows[player] = window
		end
		amount = math.min(amount, perSecond - window.Healed)
		if amount <= 0 then
			return
		end
		window.Healed += healPlayer(player, amount)
	else
		healPlayer(player, amount)
	end
end
local outCallbacks: { (player: Player) -> () } = {}
local bossCallbacks: { (bossId: string) -> () } = {}
local director: WaveDirector.WaveDirector? = nil
local wavesStopped = false -- ana boss geldi (MainBossStopsWaves): yeni dalga mobu doğmaz
local midBossSlowUntil = 0 -- run saati: bu ana kadar dalga doğuş hızı yavaş (MidBossSpawnSlowdown)
local spawnsPausedUntil = 0 -- run saati: bu ana kadar yeni düşman doğmaz (ctx.PauseSpawns)
local lastBossDeath = -math.huge -- run saati: son boss ölümü (MinBossGap)
local waveOf: { [Types.Mob]: number } = {}
local runTime = 0
-- Dalga saati: dalga tablosunun zamanları buna göre (tablo başında 0). waveSpeed ile hızlanır
-- (Endless Night x2): dalga zamanları ve doğuş hızı birlikte hızlanır, run saati değişmez.
local waveTime = 0
local waveSpeed = 1
local accumulator = 0
local random = Random.new()
local killedCallbacks: { KilledCallback } = {}
local killedBosses: { [string]: boolean } = {} -- bu run'da öldürülen bosslar
local notifySoulKill: (mob: Types.Mob, owner: Player) -> () -- ctx tanımlandıktan sonra atanır

-- Her tick yeniden doldurulan, tekrar kullanılan tablolar (döngüde tablo yaratmamak için).
local runPlayers: { Player } = {}
local playerPositions: { [Player]: Vector3 } = {}
-- Oyuncunun baktığı yön (XZ, birim). Yay vuruşu gibi yönlü silahlar için.
local playerFacing: { [Player]: Vector3 } = {}
-- Oyuncunun altındaki zeminin "ayakta duran kök" yüksekliği. Zıplarken moblar havaya kalkmasın diye
-- mob hedefi ve doğuşu bu yüksekliği kullanır (moblar yerde yürür). Zemin sunucuda aşağı ışın
-- atılarak bulunur: Humanoid.FloorMaterial sunucuda istemcinin karakteri için gecikmeli geliyor,
-- yayınlanmış oyunda zıplamanın başı "yerde" sayılıp moblar zıplıyordu.
local groundY: { [Player]: number } = {}
local GROUND_RAY = Vector3.new(0, -60, 0)
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.IgnoreWater = true
local function refreshGroundFilter()
	local characters: { Instance } = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(characters, player.Character)
		end
	end
	groundParams.FilterDescendantsInstances = characters
end

-- Performans ölçümü (son pencere)
local perfTotal, perfMax, perfTicks = 0, 0, 0

-- Yardımcılar --------------------------------------------------------------------------
local function clearOut()
	for player in outOfRun do
		player:SetAttribute("OutOfRun", nil)
	end
	table.clear(outOfRun)
end

local function refreshPlayers()
	table.clear(runPlayers)
	table.clear(playerPositions)
	table.clear(playerFacing)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 and not outOfRun[player] then
			table.insert(runPlayers, player)
			local p = root.Position
			local hit = workspace:Raycast(p, GROUND_RAY, groundParams)
			if hit then
				-- Ayakta dururken kökün zeminden yüksekliği: HipHeight + kökün yarı boyu (R15).
				groundY[player] = hit.Position.Y + humanoid.HipHeight + root.Size.Y / 2
			elseif groundY[player] == nil then
				groundY[player] = p.Y
			end
			playerPositions[player] = Vector3.new(p.X, groundY[player], p.Z)
			local look = root.CFrame.LookVector
			local flat = Vector3.new(look.X, 0, look.Z)
			if flat.Magnitude > 1e-3 then
				playerFacing[player] = flat.Unit
			end
		end
	end
end

local function nearestPlayer(position: Vector3): (Player?, Vector3?, number)
	local best: Player? = nil
	local bestPos: Vector3? = nil
	local bestDistance = math.huge
	for _, player in runPlayers do
		local pos = playerPositions[player]
		local dx, dz = pos.X - position.X, pos.Z - position.Z
		local d = math.sqrt(dx * dx + dz * dz)
		if d < bestDistance then
			best, bestPos, bestDistance = player, pos, d
		end
	end
	return best, bestPos, bestDistance
end

-- Haritanın mob alanı (MapService / Config/Maps MobArea): moblar dışında doğmaz, dışına çıkamaz.
local hasArea = false
local areaMinX, areaMaxX, areaMinZ, areaMaxZ = 0, 0, 0, 0
local areaRadius = 0 -- yuvarlak alanın yarıçapı; 0 = kutu
local areaCenterX, areaCenterZ = 0, 0
local RING_TRIES = 16

local function inArea(x: number, z: number): boolean
	if not hasArea then
		return true
	elseif areaRadius > 0 then
		local dx, dz = x - areaCenterX, z - areaCenterZ
		return dx * dx + dz * dz <= areaRadius * areaRadius
	end
	return x >= areaMinX and x <= areaMaxX and z >= areaMinZ and z <= areaMaxZ
end

-- XZ noktasını alanın içine kırpar (alan varken çağrılır).
local function clampToArea(x: number, z: number): (number, number)
	if areaRadius > 0 then
		local dx, dz = x - areaCenterX, z - areaCenterZ
		local distance = math.sqrt(dx * dx + dz * dz)
		if distance <= areaRadius then
			return x, z
		end
		-- Payı: yuvarlama hatası noktayı yeniden dışarıda saydırmasın.
		local scale = (areaRadius - 1e-3) / distance
		return areaCenterX + dx * scale, areaCenterZ + dz * scale
	end
	return math.clamp(x, areaMinX, areaMaxX), math.clamp(z, areaMinZ, areaMaxZ)
end

-- Alanın içine kırpar (alan yoksa aynısı); tablo yaratmaz, gerekmedikçe Vector3 de yaratmaz.
local function confine(position: Vector3): Vector3
	if inArea(position.X, position.Z) then
		return position
	end
	local x, z = clampToArea(position.X, position.Z)
	return Vector3.new(x, position.Y, z)
end

-- Noktanın (XZ) en yakın canlı oyuncuya uzaklığı; tablo yaratmaz.
local function nearestPlayerDistance(x: number, z: number): number
	local best = math.huge
	for _, player in runPlayers do
		local pos = playerPositions[player]
		if pos then
			local dx, dz = pos.X - x, pos.Z - z
			local d = math.sqrt(dx * dx + dz * dz)
			if d < best then
				best = d
			end
		end
	end
	return best
end

-- Doğuş güvenli mesafesi: hiçbir oyuncunun bu kadar yakınında mob doğmaz (co-op'ta herkese bakılır).
local SAFE_DISTANCE = SETTINGS.SpawnSafeDistance

local function ringPosition(center: Vector3): Vector3
	-- Alanın içinde, tüm oyunculardan güvenli uzaklıkta bir halka noktası ara. Bulunamazsa (oyuncu köşede,
	-- takım dağınık) denenenler içinde oyunculara en uzak olanı al: alana kırpılmış nokta oyuncunun
	-- dibine düşmesin.
	local bestX, bestZ, bestDistance = center.X, center.Z, -1
	for _ = 1, RING_TRIES do
		local angle = random:NextNumber() * math.pi * 2
		local radius = random:NextNumber(SETTINGS.SpawnRadiusMin, SETTINGS.SpawnRadiusMax)
		local x, z = center.X + math.cos(angle) * radius, center.Z + math.sin(angle) * radius
		if hasArea then
			x, z = clampToArea(x, z)
		end
		local d = nearestPlayerDistance(x, z)
		if d >= SAFE_DISTANCE then
			return Vector3.new(x, center.Y, z)
		end
		if d > bestDistance then
			bestX, bestZ, bestDistance = x, z, d
		end
	end
	if bestDistance < SAFE_DISTANCE and hasArea then
		-- Halka işe yaramadı: alanın dört köşesinden oyunculara en uzak olanı dene.
		for corner = 1, 4 do
			local x = if corner <= 2 then areaMinX else areaMaxX
			local z = if corner % 2 == 1 then areaMinZ else areaMaxZ
			x, z = clampToArea(x, z)
			local d = nearestPlayerDistance(x, z)
			if d > bestDistance then
				bestX, bestZ, bestDistance = x, z, d
			end
		end
	end
	return Vector3.new(bestX, center.Y, bestZ)
end

-- Haritanın mob doğma noktaları (Config/Maps; MapService run başında okur). Boşsa halka kullanılır.
local mobSpawns: { Vector3 } = {}
local bossSpawn: Vector3? = nil
local SPAWN_MAX = Config.Maps.MobSpawnMaxDistance
local SPAWN_TRIES = 6
local SPAWN_JITTER = 3

local function distanceXZ(a: Vector3, b: Vector3): number
	local dx, dz = a.X - b.X, a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

-- Oyuncunun (center) uzağında ama çok uzağında olmayan, hiçbir oyuncunun dibinde olmayan bir doğma
-- noktası; tablo yaratmaz.
local function spawnPoint(center: Vector3): Vector3
	local count = #mobSpawns
	if count == 0 then
		return ringPosition(center)
	end
	for _ = 1, SPAWN_TRIES do
		local point = mobSpawns[random:NextInteger(1, count)]
		local d = distanceXZ(point, center)
		if
			d >= SETTINGS.SpawnRadiusMin
			and d <= SPAWN_MAX
			and nearestPlayerDistance(point.X, point.Z) >= SAFE_DISTANCE + SPAWN_JITTER
		then
			return point
				+ Vector3.new(
					random:NextNumber(-SPAWN_JITTER, SPAWN_JITTER),
					0,
					random:NextNumber(-SPAWN_JITTER, SPAWN_JITTER)
				)
		end
	end
	-- Rastgele denemeler tutmadı: güvenli noktalardan oyuncuya en yakını (yoksa oyunculara en uzak nokta).
	local best, bestDistance = mobSpawns[1], math.huge
	local far, farDistance = mobSpawns[1], -1
	for i = 1, count do
		local point = mobSpawns[i]
		local safe = nearestPlayerDistance(point.X, point.Z)
		local d = distanceXZ(point, center)
		if d >= SETTINGS.SpawnRadiusMin and safe >= SAFE_DISTANCE and d < bestDistance then
			best, bestDistance = point, d
		end
		if safe > farDistance then
			far, farDistance = point, safe
		end
	end
	return if bestDistance < math.huge then best else far
end

local function spawnPosition(center: Vector3): Vector3
	return confine(spawnPoint(center))
end

local function removeMob(mob: Types.Mob)
	local wave = waveOf[mob]
	if wave and director then
		director:OnMobRemoved(wave)
	end
	waveOf[mob] = nil
	MobReplicator.OnDespawn(mob)
	pool:Despawn(mob)
end

-- Boss giriş/ölüm sinematiği: run süre boyunca durur, bütün istemciler aynı anı (sunucu saati) oynar.
-- İstemciye ReplicatedStorage "BossCinematic" = "tür:bossId:uid:x:y:z:başlangıç:süre:sıra" (sadece görsel).
-- onDone sinematik bitince (sinematik kapalıysa hemen) çağrılır; run o arada bittiyse çağrılmaz.
local function playCinematic(kind: "Intro" | "Death", boss: Types.Mob, onDone: (() -> ())?)
	local entry = CINEMATICS.Bosses[boss.TypeId]
	local duration = if kind == "Intro" then CINEMATICS.IntroDuration else CINEMATICS.DeathDuration
	local skip = entry ~= nil and (if kind == "Intro" then entry.SkipIntro else entry.SkipDeath) == true
	if not CINEMATICS.Enabled or duration <= 0 or skip then
		if onDone then
			onDone()
		end
		return
	end
	cinematicSeq = (cinematicSeq + 1) % 1000
	cinematicToken += 1
	local token = cinematicToken
	local p = boss.Position
	local value = string.format(
		"%s:%s:%d:%.2f:%.2f:%.2f:%.3f:%.2f:%d",
		kind,
		boss.TypeId,
		boss.Uid,
		p.X,
		p.Y,
		p.Z,
		workspace:GetServerTimeNow(),
		duration,
		cinematicSeq
	)
	ReplicatedStorage:SetAttribute("BossCinematic", value)
	SwarmService:SetPaused(true, "Cinematic")
	task.delay(duration, function()
		if token ~= cinematicToken then
			return -- run bitti ya da yeni sinematik başladı
		end
		SwarmService:SetPaused(false, "Cinematic")
		if SwarmService.Running then
			if onDone then
				onDone()
			end
			for _, callback in cinematicEndedCallbacks do
				task.spawn(callback)
			end
		end
	end)
end

local function killMob(mob: Types.Mob, source: Types.DamageSource)
	if source.Owner then
		notifySoulKill(mob, source.Owner)
	end
	for _, callback in killedCallbacks do
		task.spawn(callback, mob, source)
	end
	-- Boss çağırması XP vermez (Ekin; spawnSummon işaretler).
	local xp = if mob.State.NoXp then 0 else UNITS[mob.TypeId].XpDrop * xpScale
	if xp > 0 then
		orbs:Spawn(mob.Position, xp)
	end
	-- Altın run sonunda MatchService'te toplanır (OnMobKilled), yerde altın yok.
	local bossIndex = table.find(activeBosses, mob)
	if bossIndex then
		table.remove(activeBosses, bossIndex)
		killedBosses[mob.TypeId] = true
		lastBossDeath = runTime
		playCinematic("Death", mob)
		removeMob(mob)
		-- Ölüm istemciye hemen gitsin: tick dışında (ör. hata ayıklama komutu) öldüyse run sinematikte
		-- durduğu için bir sonraki Flush sinematik bitince olur ve ölüm animasyonu kamera dönünce oynardı.
		MobReplicator.Flush(pool.Active, pool.ActiveCount)
		return
	end
	removeMob(mob)
end

-- Dakikaya göre mob çarpanları (WaveSetConfig.HealthPerMinute / DamagePerMinute; bosslar hariç).
local function timeHealthScale(): number
	local d = director
	local perMinute = d and d.WaveSet.HealthPerMinute or 0
	return 1 + perMinute * runTime / 60
end

local function timeDamageScale(): number
	local d = director
	local perMinute = d and d.WaveSet.DamagePerMinute or 0
	return 1 + perMinute * runTime / 60
end

-- Context: içerik modüllerinin motora tek erişim yolu -----------------------------------
local function getStats(player: Player): Types.Stats
	local provider = statsProvider
	if provider then
		return provider(player)
	end
	return Config.PlayerStats
end

local spawnSummon: (mobId: string, position: Vector3) -> boolean
-- DamagePlayer'ın hasar yansıtması ctx.DealDamage'i kullanır (ctx tanımlandıktan sonra atanır).
local reflectDamage: (mob: Types.Mob, baseDamage: number, source: Types.DamageSource) -> number

local ctx: Types.Context
ctx = {
	-- Silahlar önce menzildeki bossu hedefler (Ekin), boss yoksa en yakın mob.
	FindNearestMob = function(position, range)
		local best: Types.Mob? = nil
		local bestDistance = range
		for _, boss in activeBosses do
			local distance = (boss.Position - position).Magnitude
			if boss.Alive and not boss.State.Invulnerable and distance <= bestDistance then
				best = boss
				bestDistance = distance
			end
		end
		return best or grid:FindNearest(position, range)
	end,
	FindMobsInRadius = function(position, radius, out)
		return grid:QueryRadius(position, radius, out)
	end,
	DealDamage = function(mob, baseDamage, source)
		if not mob.Alive or mob.State.Invulnerable or mob.State.Ally then
			return 0 -- faz geçişindeki boss dokunulmaz (BossRunner)
		end
		local damage = math.max(baseDamage, 0)
		-- Oyuncu kaynaklı hasar: Damage statı ve krit SADECE burada uygulanır.
		local owner = source.Owner
		-- Raw kaynak (hasar yansıtma): sahibin statları ve krit uygulanmaz, can çalmaz.
		local raw = source.Raw == true
		if owner then
			local crit = false
			if not raw then
				damage *= soulRuntime:DamageDealt(owner, mob, source, ctx) * MobStatus.DamageTaken(mob, runTime) * WeaponMastery.Factor(
					owner,
					source.SourceId
				)
				damage, crit = PlayerAttack.Roll(damage, getStats(owner), mob.TypeId, random)
				if crit then
					damage *= soulRuntime:CritDealt(owner, ctx)
				end
			end
			DamageReplicator.OnHit(owner, mob, damage, crit)
		end
		mob.Health -= damage
		if owner and damage > 0 and not raw then
			if source.LifeSteal then
				lifeSteal(weaponLifeSteal, owner, source.LifeSteal, source.LifeStealPerSecond)
			end
			local statSteal = getStats(owner).LifeSteal or 0
			if statSteal > 0 then
				lifeSteal(statLifeSteal, owner, damage * statSteal, Config.StatRules.LifeStealPerSecond)
			end
		end
		if mob.Health <= 0 then
			killMob(mob, source)
		elseif owner and damage > 0 and not raw and not mobStatus.Ticking then
			soulRuntime:OnHit(owner, mob, source, ctx)
		end
		return damage
	end,
	HealPlayer = function(player, amount)
		return healPlayer(player, amount)
	end,
	ShieldPlayer = function(player, amount, duration)
		local current = absorbShields[player]
		local left = if current and runTime < current.Until then current.Amount else 0
		amount = math.max(amount, left)
		absorbShields[player] = { Amount = amount, Until = runTime + duration }
		player:SetAttribute("SoulShield", amount)
	end,
	BuffPlayer = function(player, id, bonuses, duration)
		soulRuntime:Buff(player, id, bonuses, duration, runTime)
	end,
	DashPlayer = function(player, direction, distance, duration, height, steer, hold)
		local from = playerPositions[player]
		if from == nil then
			return Vector3.zero
		end
		return PlayerDash.Move(player, from, direction, distance, duration, height or 0, steer or 0, hold or 0, confine)
	end,
	CutEnemyProjectiles = function(position, radius)
		enemyShots:CutInRadius(position, radius, ProjectileReplicator.OnEnd)
	end,
	ProtectPlayer = function(player, duration)
		shieldUntil[player] = math.max(shieldUntil[player] or 0, os.clock() + duration)
	end,
	GetHealthRatio = function(player)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		return if humanoid and humanoid.MaxHealth > 0 then humanoid.Health / humanoid.MaxHealth else 0
	end,
	GetSoulState = function(player)
		return soulRuntime:State(player)
	end,
	ReviveTeammate = function(owner, health, protection)
		return if reviveProvider then reviveProvider(owner, health, protection) else "NoneDead"
	end,
	DamagePlayer = function(player, baseDamage, source)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid == nil or humanoid.Health <= 0 then
			return
		end
		local shieldEnd = shieldUntil[player]
		if shieldEnd and os.clock() < shieldEnd then
			return
		end
		local stats = getStats(player)
		-- Kaçınma: gelen hasar tamamen boşa çıkar.
		if random:NextNumber() < soulRuntime:DodgeChance(player, stats.DodgeChance or 0, ctx) then
			soulRuntime:OnDodge(player, ctx)
			return
		end
		if soulRuntime:BlocksHit(player, source, ctx) then
			return
		end
		-- Tavan Config.StatRules'ta (StatService kırpar).
		local reduction = math.max(stats.DamageReduction or 0, 0)
		-- Mob kaynaklı hasar dakikaya göre artar (temas, mob mermisi, patlama); boss hasarı artmaz.
		local timeScale = if Config.Mobs[source.SourceId] then timeDamageScale() else 1
		local difficulty = if BOSSES[source.SourceId] then difficultyBossDamage else difficultyDamage
		local taken = baseDamage
			* difficulty
			* endlessDamage
			* timeScale
			* (1 - reduction)
			* soulRuntime:DamageTaken(player, source, ctx)
		local absorb = absorbShields[player]
		if absorb and runTime < absorb.Until then
			local absorbed = math.min(absorb.Amount, taken)
			absorb.Amount -= absorbed
			taken -= absorbed
			if absorb.Amount <= 0 then
				clearAbsorb(player)
			else
				player:SetAttribute("SoulShield", absorb.Amount)
			end
			if taken <= 0 then
				return
			end
		end
		local protection = if taken >= humanoid.Health then soulRuntime:SurvivesLethal(player, ctx) else nil
		if protection then
			humanoid.Health = 1
			shieldUntil[player] = math.max(shieldUntil[player] or 0, os.clock() + protection)
		else
			humanoid:TakeDamage(taken)
		end
		soulRuntime:OnHurt(player, source, ctx)
		-- Hasar yansıtma: yakındaki düşmanlar alınan hasarın DamageReflect katını alır.
		local reflect = stats.DamageReflect or 0
		local position = playerPositions[player]
		if reflect > 0 and taken > 0 and position then
			local n = grid:QueryRadius(position, Config.StatRules.ReflectRadius, reflectHits)
			local reflectSource = { Owner = player, SourceId = REFLECT_SOURCE, Raw = true }
			for i = 1, n do
				local mob = reflectHits[i]
				reflectHits[i] = nil :: any
				if mob.Alive and not mob.State.Invulnerable then
					reflectDamage(mob, taken * reflect, reflectSource)
				end
			end
		end
	end,
	StunPlayer = function(player, duration)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if character == nil or humanoid == nil or humanoid.Health <= 0 then
			return
		end
		local shieldEnd = shieldUntil[player]
		if shieldEnd and os.clock() < shieldEnd then
			return -- kalkanlı (yeni doğmuş / dirilmiş) oyuncu sersemlemez
		end
		-- Sersemletme: karakter durur; StatService bu süre bitmeden hızı geri vermez (StunnedUntil).
		local untilTime = os.clock() + duration
		character:SetAttribute("StunnedUntil", math.max(character:GetAttribute("StunnedUntil") or 0, untilTime))
		-- İstemcideki gösterge için bitiş sunucu saatiyle (workspace:GetServerTimeNow); herkese görünür.
		local endsAt = workspace:GetServerTimeNow() + duration
		character:SetAttribute("StunEndsAt", math.max(character:GetAttribute("StunEndsAt") or 0, endsAt))
		humanoid.WalkSpeed = 0
		task.delay(duration, function()
			if character.Parent and humanoid.Parent and os.clock() >= (character:GetAttribute("StunnedUntil") or 0) then
				humanoid.WalkSpeed = PlayerSpeed.Get(getStats(player))
			end
		end)
	end,
	SpawnProjectile = function(spec, source)
		local owner = source.Owner
		if owner then
			PlayerAttack.PrepareProjectile(spec, getStats(owner)) -- Bounces ve Area statları
		end
		local p = projectiles:Spawn(spec, source)
		if p then
			ProjectileReplicator.OnSpawn(p.Id, spec.VisualId, spec.Origin, p.DirX, p.DirZ, p.Speed, spec.Range)
		end
	end,
	-- Silah etkileri (itme, yavaşlatma): bosslar ve itilemez moblar (Giant Demon) etkilenmez.
	PushMob = function(mob, offset)
		if not mob.Alive or BOSSES[mob.TypeId] or UNITS[mob.TypeId].Unpushable then
			return
		end
		mob.Position = confine(mob.Position + Vector3.new(offset.X, 0, offset.Z))
	end,
	SlowMob = function(mob, factor, duration)
		if not mob.Alive or BOSSES[mob.TypeId] or UNITS[mob.TypeId].Unpushable then
			return
		end
		MobSlow.Apply(mob, factor, duration, runTime)
	end,
	FreezeMob = function(mob, duration, bossDuration)
		if BOSSES[mob.TypeId] then
			duration = bossDuration or 0
		end
		if mob.Alive and duration > 0 then
			MobStatus.Freeze(mob, duration, runTime)
		end
	end,
	PauseSpawns = function(duration)
		spawnsPausedUntil = math.max(spawnsPausedUntil, runTime + duration)
	end,
	SummonAlly = function(typeId, position, spec)
		if UNITS[typeId] == nil or pool:IsFull() then
			return false
		end
		local mob = pool:Spawn(typeId, confine(position), 1, runTime)
		if mob == nil then
			return false
		end
		Allies.Set(mob, spec, false, runTime)
		MobReplicator.OnSpawn(mob)
		return true
	end,
	ConvertMob = function(mob, spec)
		if not mob.Alive or mob.State.Ally or BOSSES[mob.TypeId] then
			return false
		end
		Allies.Set(mob, spec, true, runTime)
		return true
	end,
	CountAllies = function(owner, group)
		local count = 0
		for i = 1, pool.ActiveCount do
			local ally = Allies.Get(pool.Active[i])
			if ally and ally.Spec.Source.Owner == owner and ally.Spec.Group == group then
				count += 1
			end
		end
		return count
	end,
	WasBossKilled = function(bossId)
		return killedBosses[bossId] == true
	end,
	DrainHealth = function(player, ratio)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			humanoid.Health = math.max(humanoid.Health - humanoid.MaxHealth * ratio, 1)
		end
	end,
	GetRunLevel = function()
		local runState = ReplicatedStorage:FindFirstChild("RunState")
		return tonumber(runState and runState:GetAttribute("Level")) or 1
	end,
	WeakenMob = function(mob, bonus, duration)
		if mob.Alive then
			MobStatus.Weaken(mob, bonus, duration, runTime)
		end
	end,
	BurnMob = function(mob, spec)
		if mob.Alive then
			mobStatus:Burn(mob, spec, runTime)
		end
	end,
	IsBurning = MobStatus.IsBurning,
	SpawnEffect = function(spec)
		local anchor = spec.Anchor
		ProjectileReplicator.OnEffect(spec, if anchor then playerPositions[anchor] else nil)
	end,
	DrawOrbit = ProjectileReplicator.OnOrbit,
	SpawnMob = function(mobId, position)
		return spawnSummon(mobId, position)
	end,
	PlaySound = function(owner, name)
		ProjectileReplicator.OnSound(name, if owner then owner.UserId else 0)
	end,
	SpawnTelegraph = function(spec)
		ProjectileReplicator.OnTelegraph(
			spec.Shape,
			spec.Position,
			spec.Direction,
			spec.Length,
			spec.Width,
			spec.Duration
		)
	end,
	SpawnEnemyProjectile = function(spec, source)
		-- Kimlik oyuncu mermileriyle aynı sayaçtan: istemcide iki mermi aynı kimliği almasın.
		projectiles.NextId = (projectiles.NextId + 1) % 65536
		local shot = enemyShots:Spawn(projectiles.NextId, spec, source)
		if shot then
			ProjectileReplicator.OnSpawn(
				shot.Id,
				spec.VisualId,
				spec.Origin,
				shot.DirX,
				shot.DirZ,
				shot.Speed,
				spec.Range
			)
		end
	end,
	DespawnMob = function(mob)
		if mob.Alive and BOSSES[mob.TypeId] == nil then
			removeMob(mob)
		end
	end,
	GetStats = getStats,
	GetPlayerPosition = function(player)
		return playerPositions[player]
	end,
	GetPlayerFacing = function(player)
		return playerFacing[player]
	end,
	GetPlayers = function()
		return runPlayers
	end,
	Now = function()
		return runTime
	end,
}
reflectDamage = ctx.DealDamage
notifySoulKill = function(mob, owner)
	soulRuntime:OnKill(owner, mob, ctx)
end

-- Doğuş --------------------------------------------------------------------------------
-- Ölçekleme için oyuncu sayısı: run sunucusundaki oyuncular (ölüler dahil, run'ı onlarla
-- başlattık), 1..4. Studio'da lobiden run'a dönüşen sunucuda da aynı.
local function playerCount(): number
	return math.clamp(#Players:GetPlayers(), 1, 4)
end

-- Sürü doğuşu (MobConfig.PackSize): aynı tipin ardışık doğuşları aynı noktanın çevresine düşer.
local PACK_JITTER = 3 -- sürünün doğuş noktası çevresine dağılma yarıçapı (stud)
local packs: { [string]: { Center: Vector3, Left: number } } = {}

local function mobSpawnPosition(config: Types.MobConfig, anchorPos: Vector3): Vector3
	local size = config.PackSize
	if size == nil or size <= 1 then
		return spawnPosition(anchorPos)
	end
	local pack = packs[config.Id]
	-- Sürünün noktası bu arada bir oyuncunun dibine düştüyse yeni nokta seç.
	if
		pack == nil
		or pack.Left <= 0
		or nearestPlayerDistance(pack.Center.X, pack.Center.Z) < SAFE_DISTANCE + PACK_JITTER
	then
		pack = { Center = spawnPosition(anchorPos), Left = size }
		packs[config.Id] = pack
	end
	local p = pack :: { Center: Vector3, Left: number }
	p.Left -= 1
	local angle = random:NextNumber() * math.pi * 2
	local r = random:NextNumber() * PACK_JITTER
	return confine(p.Center + Vector3.new(math.cos(angle) * r, 0, math.sin(angle) * r))
end

-- Doğuştaki can: oyuncu sayısı × zorluk × Endless Night dalgası × dakika.
local function mobMaxHealth(config: Types.MobConfig): number
	return config.MaxHealth * SCALING.MobHealth[playerCount()] * difficultyHealth * endlessHealth * timeHealthScale()
end

local function spawnFromWave(mobId: string, waveIndex: number): boolean
	if pool:IsFull() or #runPlayers == 0 then
		return false
	end
	local anchor = runPlayers[random:NextInteger(1, #runPlayers)]
	local config = Config.Mobs[mobId]
	local mob = pool:Spawn(mobId, mobSpawnPosition(config, playerPositions[anchor]), mobMaxHealth(config), runTime)
	if mob == nil then
		return false
	end
	waveOf[mob] = waveIndex
	-- Doğar doğmaz temas hasarı yok: oyuncu yeni mobu görüp kaçabilsin.
	mob.NextContactTime = runTime + SETTINGS.SpawnContactGrace
	MobReplicator.OnSpawn(mob)
	return true
end

-- Boss çağırması: dalgaya bağlı değil (dalga sayacına girmez), MaxAlive'a takılmaz, havuz doluysa doğmaz,
-- ölünce XP vermez.
spawnSummon = function(mobId: string, position: Vector3): boolean
	local config = Config.Mobs[mobId]
	if config == nil or pool:IsFull() or #runPlayers == 0 or runTime < spawnsPausedUntil then
		return false
	end
	local mob = pool:Spawn(mobId, confine(position), mobMaxHealth(config), runTime)
	if mob == nil then
		return false
	end
	mob.State.NoXp = true -- çağrılan mob ölünce XP vermez (State havuzda temizlenir)
	MobReplicator.OnSpawn(mob)
	return true
end

local onOrbCollected: (orb: XpOrbs.Orb, player: Player) -> ()

-- Boss havuz doluysa bile doğar: yer açmak için bir dalga mobu kaldırılır.
local function spawnBoss(bossId: string): boolean
	if #runPlayers == 0 then
		return false
	end
	if #activeBosses > 0 or runTime < lastBossDeath + SETTINGS.MinBossGap then
		return false -- bir boss ölmeden ve ölümünden MinBossGap sn geçmeden sıradaki gelmez (Ekin)
	end
	if pool:IsFull() then
		local active = pool.Active
		for i = pool.ActiveCount, 1, -1 do
			if BOSSES[active[i].TypeId] == nil then
				removeMob(active[i])
				break
			end
		end
	end
	local anchor = runPlayers[random:NextInteger(1, #runPlayers)]
	local config = BOSSES[bossId]
	local override = config.DifficultyOverrides and config.DifficultyOverrides[difficultyId]
	local baseHealth = config.MaxHealth * (override and override.HealthMultiplier or 1)
	local health = baseHealth * SCALING.BossHealth[playerCount()] * difficultyBossHealth * endlessHealth
	local boss = pool:Spawn(bossId, bossSpawn or spawnPosition(playerPositions[anchor]), health, runTime)
	if boss == nil then
		return false
	end
	table.insert(activeBosses, boss)
	MobReplicator.OnSpawn(boss)
	if config.Kind == "MainBoss" and SETTINGS.MainBossStopsWaves then
		wavesStopped = true
	elseif config.Kind == "MidBoss" then
		midBossSlowUntil = runTime + SETTINGS.MidBossSpawnSlowdown.Duration
	end
	print(`[Swarm] Boss geldi: {bossId} ({config.Kind})`)
	-- Analitik ve ana boss bedava seviyesi (kart ekranı) giriş sinematiği bitince.
	playCinematic("Intro", boss, function()
		for _, callback in bossCallbacks do
			task.spawn(callback, bossId)
		end
	end)
	-- XP süpürmesi sinematik başladıktan sonra: süpürme seviye atlatırsa kart ekranı sinematiğin
	-- üstünde açılmasın, "Cinematic" duraklaması bitince açılsın (ProgressionService).
	if Config.Progression.BossXpVacuum then
		orbs:CollectAll(runPlayers, playerPositions, onOrbCollected) -- boss öncesi yerdeki tüm XP
	end
	return true
end

-- İstemcideki boss can çubuğu: ReplicatedStorage "BossId", "BossHealth" (0..1) ve can sayısı
-- "BossHP" / "BossMaxHP" (tam sayı). Can sayısı değişince yazılır.
local function publishBoss()
	local boss = activeBosses[1]
	local hp = if boss then math.max(math.ceil(boss.Health), 0) else -1
	local maxHp = if boss then math.max(math.ceil(boss.MaxHealth), 1) else 0
	if hp == publishedBossHealth and maxHp == publishedBossMaxHealth then
		return
	end
	publishedBossHealth = hp
	publishedBossMaxHealth = maxHp
	ReplicatedStorage:SetAttribute("BossId", if boss then boss.TypeId else "")
	if boss == nil then
		ReplicatedStorage:SetAttribute("BossRegen", "") -- can yenileme durumu (BossRunner yazar)
	end
	ReplicatedStorage:SetAttribute("BossMaxHP", maxHp)
	ReplicatedStorage:SetAttribute("BossHP", math.max(hp, 0))
	ReplicatedStorage:SetAttribute("BossHealth", if boss then math.clamp(boss.Health / boss.MaxHealth, 0, 1) else 0)
end

-- Tick ---------------------------------------------------------------------------------
local function chase(mob: Types.Mob, moveSpeed: number, dt: number)
	local target, targetPos, distance = nearestPlayer(mob.Position)
	if target == nil or targetPos == nil then
		return
	end
	mob.TargetUserId = target.UserId
	-- Oyuncunun içine girmesin: Hitbox kenarı oyuncuya değince durur. (Mobların birbirini itmesi F1-3.)
	local remaining = distance - UNITS[mob.TypeId].HitboxRadius - PLAYER_RADIUS
	if remaining > 1e-3 then
		local step = math.min(moveSpeed * MobSlow.Factor(mob, runTime) * dt, remaining) / distance
		local p = mob.Position
		mob.Position = Vector3.new(p.X + (targetPos.X - p.X) * step, targetPos.Y, p.Z + (targetPos.Z - p.Z) * step)
	end
end

-- Mobların birbirinin içine girmesini engeller: XZ'de çakışan her çifti, çakışmanın
-- SeparationStrength kadarıyla iki yana iter. Sadece komşu 3x3 kareye bakar.
-- SeparationIterations kez tekrarlanır: kalabalıkta arkadakilerin baskısını öndekilere yayar.
local radiusOf: { [Types.Mob]: number } = {}
local unpushable: { [Types.Mob]: boolean } = {} -- MobConfig.Unpushable: itişmede yerinden oynamaz

local function separatePass(strength: number)
	local active = pool.Active
	for i = 1, pool.ActiveCount do
		local mob = active[i]
		if mob.State.Ally then
			continue
		end
		local radius = radiusOf[mob]
		local cx, cz = grid:CellOf(mob.Position)
		for dx = -1, 1 do
			for dz = -1, 1 do
				local cell, n = grid:Cell(cx + dx, cz + dz)
				if cell then
					for k = 1, n do
						local other = cell[k]
						-- Her çift bir kez: sadece Uid'si büyük olanla.
						if other.Uid > mob.Uid and other.Alive then
							local a, b = mob.Position, other.Position
							local ox, oz = b.X - a.X, b.Z - a.Z
							local minDistance = radius + radiusOf[other]
							local distSq = ox * ox + oz * oz
							if distSq < minDistance * minDistance then
								local dist = math.sqrt(distSq)
								local nx, nz
								if dist < 1e-4 then
									-- Tam üst üste: Uid'den sabit bir yön seç (rastgelelik yok, tekrarlanabilir).
									local angle = (mob.Uid * 2.399963) % (math.pi * 2)
									nx, nz, dist = math.cos(angle), math.sin(angle), 0
								else
									nx, nz = ox / dist, oz / dist
								end
								local push = (minDistance - dist) * strength
								local fixedA, fixedB = unpushable[mob], unpushable[other]
								if fixedA and not fixedB then
									other.Position = Vector3.new(b.X + nx * push * 2, b.Y, b.Z + nz * push * 2)
								elseif fixedB and not fixedA then
									mob.Position = Vector3.new(a.X - nx * push * 2, a.Y, a.Z - nz * push * 2)
								else
									mob.Position = Vector3.new(a.X - nx * push, a.Y, a.Z - nz * push)
									other.Position = Vector3.new(b.X + nx * push, b.Y, b.Z + nz * push)
								end
							end
						end
					end
				end
			end
		end
	end
end

-- İtişme mobları oyuncunun içine sokabilir: oyuncuya Hitbox + gövde yarıçapından yakın mobu
-- dışarı, oyuncudan uzağa iter. En fazla 4 oyuncu, ızgarayla sadece yakındaki moblar.
local nearPlayer: { Types.Mob } = {}
local MAX_HITBOX = 0
for _, mobConfig in UNITS do
	MAX_HITBOX = math.max(MAX_HITBOX, mobConfig.HitboxRadius)
end

local function pushOutOfPlayers()
	for _, center in playerPositions do
		-- +2: itişme mobu ızgara kurulduktan sonra biraz kaydırmış olabilir.
		local n = grid:QueryRadius(center, MAX_HITBOX + PLAYER_RADIUS + 2, nearPlayer)
		for k = 1, n do
			local mob = nearPlayer[k]
			-- Oyuncular bossu hiçbir koşulda itemez (Ekin); atılan boss da oyuncunun içinden geçip hasar verir.
			-- Boss kovalarken zaten hitbox kenarında durur (chase).
			if BOSSES[mob.TypeId] then
				continue
			end
			local p = mob.Position
			local dx, dz = p.X - center.X, p.Z - center.Z
			local minDistance = radiusOf[mob] + PLAYER_RADIUS
			local distSq = dx * dx + dz * dz
			if distSq < minDistance * minDistance then
				local dist = math.sqrt(distSq)
				if dist < 1e-4 then
					local angle = (mob.Uid * 2.399963) % (math.pi * 2)
					dx, dz, dist = math.cos(angle), math.sin(angle), 1
				end
				local scale = minDistance / dist
				mob.Position = Vector3.new(center.X + dx * scale, p.Y, center.Z + dz * scale)
			end
		end
	end
end

local function separate()
	local active = pool.Active
	table.clear(radiusOf)
	table.clear(unpushable)
	for i = 1, pool.ActiveCount do
		local mob = active[i]
		local unit = UNITS[mob.TypeId]
		radiusOf[mob] = unit.HitboxRadius
		if unit.Unpushable then
			unpushable[mob] = true
		end
	end
	local strength = SETTINGS.SeparationStrength * 0.5 -- çakışma iki moba paylaştırılır
	for _ = 1, SETTINGS.SeparationIterations do
		separatePass(strength)
	end
end

-- Mermiler ve silahlar -------------------------------------------------------------------
local function onProjectileHit(p: ProjectileSystem.Projectile, mob: Types.Mob)
	local position = mob.Position -- mob ölünce havuza döner
	ctx.DealDamage(mob, p.Damage, p.Source)
	local hitEffect = Config.Visuals.ShotHits[p.VisualId]
	if hitEffect then
		ctx.SpawnEffect({ EffectId = hitEffect, Position = position, Radius = 1 })
	end
	local onHit = p.OnHit
	if onHit then
		onHit(mob)
	end
end

local function onProjectileEarlyEnd(p: ProjectileSystem.Projectile)
	ProjectileReplicator.OnEnd(p.Id)
end

-- Sekme: istemcide eski parça biter, sekme noktasından yeni yöne yeni bir parça çizilir.
local function onProjectileBounce(p: ProjectileSystem.Projectile, oldId: number)
	ProjectileReplicator.OnEnd(oldId)
	ProjectileReplicator.OnSpawn(p.Id, p.VisualId, Vector3.new(p.X, p.Y, p.Z), p.DirX, p.DirZ, p.Speed, p.Remaining)
end

-- Oyuncunun silah listesi; ilk kez istenince kuşandığı silahla (profil, MatchService verir)
-- başlar. Verilemezse Config.Swarm.DefaultWeapon.
local function startingWeapon(player: Player): string
	local provider = startingWeaponProvider
	local id = provider and provider(player)
	local config = id and Config.Weapons[id]
	if config and not config.IsEvolution then
		return id :: string
	end
	return SETTINGS.DefaultWeapon
end

-- HUD silah yuvaları: oyuncu niteliği "RunWeapons" = "id:seviye,id:seviye" (sadece değişince yazılır).
local function publishWeapons(player: Player)
	local parts = {}
	for _, weapon in loadouts[player] or {} do
		table.insert(parts, `{weapon.Id}:{weapon.Level}`)
	end
	player:SetAttribute("RunWeapons", table.concat(parts, ","))
end

local function loadoutOf(player: Player): { WeaponBase.Weapon }
	local weapons = loadouts[player]
	if weapons == nil then
		weapons = { WeaponBase.new(startingWeapon(player), player, 1) }
		loadouts[player] = weapons
		publishWeapons(player)
	end
	return weapons :: { WeaponBase.Weapon }
end

local function tickWeapons(dt: number)
	for _, player in runPlayers do
		for _, weapon in loadoutOf(player) do
			weapon:Tick(dt, ctx)
		end
	end
end

-- Q ya da ulti: beklemeyi ilerletir, istek varsa ve yetenek hazırsa çalıştırır, HUD niteliğini yazar.
-- HUD: kalan tam saniye; 0 = hazır, -1 = bu run'da kullanıldı.
local function tickSoulSlot(
	player: Player,
	slot: SoulSlot,
	soulId: string,
	ability: Types.SoulAbility,
	activate: Behaviors.SoulAbilityFn,
	tier: number,
	dt: number
)
	local used = soulUsed[slot]
	local remaining = math.max((soulCooldowns[slot][player] or 0) - dt, 0)
	local recast = soulRuntime:CanRecast(player, slot, runTime)
	if soulRequests[slot][player] then
		soulRequests[slot][player] = nil
		if (remaining <= 0 or recast) and not used[player.UserId] then
			local source = soulSources[player]
			if source == nil or source.SourceId ~= soulId then
				source = { Owner = player, SourceId = soulId }
				soulSources[player] = source
			end
			local done, notice = activate(player, ability, tier, ctx, source :: Types.DamageSource)
			if done then
				soulActivations += 1
				SoulSound.Play(player, soulId, if recast and slot == "Skill" then "Recast" else slot, ctx)
				if ability.SceneTime then
					ctx.ProtectPlayer(player, SoulRuntime.SceneProtection(ability.SceneTime))
					Remotes.SoulScene:FireClient(player, soulId)
				end
				if ability.OncePerRun then
					used[player.UserId] = true
				elseif not recast then
					remaining = ability.Cooldown
				end
				recast = soulRuntime:CanRecast(player, slot, runTime)
			elseif notice then
				Remotes.Notice:FireClient(player, notice)
			end
		end
	end
	soulCooldowns[slot][player] = remaining
	-- İkinci basış beklenirken tuş hazır görünür.
	local shown = if used[player.UserId] then -1 elseif recast then 0 else math.ceil(remaining)
	if shownCooldowns[slot][player] ~= shown then
		shownCooldowns[slot][player] = shown
		player:SetAttribute("SoulAbility", soulId)
		player:SetAttribute(`Soul{slot}Cooldown`, shown)
	end
end

-- Kuşanılan Soul: pasif yarım saniyede bir, Q ve ulti oyuncu isteyince (stat bonuslarını StatService uygular).
local function tickSouls(dt: number)
	for player, absorb in absorbShields do
		if runTime >= absorb.Until then
			clearAbsorb(player)
		end
	end
	soulRuntime:StepBuffs(runTime)
	mobStatus:Step(ctx)
	local provider = soulProvider
	if provider == nil then
		return
	end
	soulPassiveElapsed += dt
	local passiveStep = 0
	if soulPassiveElapsed >= SOUL_PASSIVE_STEP then
		passiveStep = soulPassiveElapsed
		soulPassiveElapsed = 0
	end
	for _, player in runPlayers do
		local soulId, tier = provider(player)
		local config = soulId and Config.Souls[soulId]
		local definition = soulId and Content.Souls[soulId]
		if soulId and config and definition then
			soulRuntime:Tick(player, tier, ctx, dt, passiveStep)
			if config.Skill and definition.Skill then
				tickSoulSlot(player, "Skill", soulId, config.Skill, definition.Skill, tier, dt)
			end
			if config.Ultimate and definition.Ultimate then
				tickSoulSlot(player, "Ultimate", soulId, config.Ultimate, definition.Ultimate, tier, dt)
			end
		end
	end
end

-- XP orb'ları ------------------------------------------------------------------------------
local function pickupRange(player: Player): number
	return getStats(player).PickupRange or 0
end

function onOrbCollected(orb: XpOrbs.Orb, player: Player)
	if xpScale <= 0 then
		return -- Endless Night başlamadan yerde kalan orb'lar da XP vermez
	end
	for _, callback in xpCallbacks do
		callback(orb.Value, player)
	end
end

local function tick(dt: number)
	runTime += dt
	-- Sıradaki boss gelemiyorsa dalga saati bossun BossWaveHold sn öncesinde bekler (Config.Swarm).
	local upcoming = director and director.Bosses[director.NextBoss]
	-- Saat, MinBossGap bitmeden BossWaveHold sn önce yürümeye başlar: boss tam MinBossGap'te gelir.
	local bossBlocked = #activeBosses > 0 or runTime < lastBossDeath + SETTINGS.MinBossGap - SETTINGS.BossWaveHold
	if not (upcoming and bossBlocked and waveTime >= upcoming.Time - SETTINGS.BossWaveHold) then
		waveTime += dt * waveSpeed
	end
	local shownTime = math.floor(runTime)
	if shownTime ~= shownRunTime then
		shownRunTime = shownTime
		ReplicatedStorage:SetAttribute("RunTime", shownTime) -- HUD süresi (duraklamada durur)
	end
	refreshPlayers()
	if #runPlayers == 0 then
		return
	end

	local activeDirector = director
	if activeDirector and not wavesStopped and runTime >= spawnsPausedUntil then
		local n = playerCount()
		-- Ara boss canlıyken de yavaş (Ekin: boss dövüşünde oyuncu moblarla uğraşmasın); doğduktan sonra en az Duration sn.
		local slowed = runTime < midBossSlowUntil
		if not slowed then
			for _, boss in activeBosses do
				if BOSSES[boss.TypeId].Kind == "MidBoss" then
					slowed = true
					break
				end
			end
		end
		local slowdown = SETTINGS.MidBossSpawnSlowdown
		local slow = if slowed then slowdown.RateMultiplier else 1
		local aliveSlow = if slowed then slowdown.MaxAliveMultiplier else 1
		activeDirector:Step(
			waveTime,
			dt * waveSpeed,
			spawnFromWave,
			spawnBoss,
			SCALING.SpawnRate[n] * endlessRate * slow,
			SCALING.MaxAlive[n] * aliveSlow
		)
	end

	local active = pool.Active
	local i = pool.ActiveCount
	while i >= 1 do
		local mob = active[i]
		local ally = Allies.Get(mob)
		if ally then
			if runTime < ally.Until then
				Allies.Tick(mob, ally, ctx, dt)
			elseif ally.Converted then
				mob.State.Ally = nil
				killMob(mob, ally.Spec.Source)
			else
				removeMob(mob)
			end
			i = math.min(i - 1, pool.ActiveCount)
			continue
		end
		local config = UNITS[mob.TypeId]
		local bossConfig = BOSSES[mob.TypeId]
		local frozen = MobStatus.IsFrozen(mob, runTime)
		if frozen then
			-- Donan mob hareket etmez, saldırmaz; yanan fitili (Bloated Spider) de durur.
			if mob.State.ExplodeAt then
				mob.State.ExplodeAt += dt
			end
		elseif bossConfig then
			BossRunner.Tick(mob, bossConfig, Content.Bosses[mob.TypeId], ctx, dt, chase)
		else
			local behavior = Content.Mobs[mob.TypeId]
			if behavior then
				behavior.Tick(mob, mob.State, config :: Types.MobConfig, ctx, dt)
			else
				chase(mob, config.MoveSpeed, dt)
			end
		end

		-- Davranış mobu kaldırmış olabilir (kendini patlatan mob): ölü mob temas hasarı vermez.
		local target, targetPos, distance = nil, nil, 0
		if mob.Alive then
			target, targetPos, distance = nearestPlayer(mob.Position)
		end
		if target and targetPos then
			if distance > SETTINGS.DespawnDistance and bossConfig == nil then
				-- Çok geride kaldı: silmek yerine oyuncunun etrafına geri al (boss yerinde kalır, kovalar).
				mob.Position = spawnPosition(targetPos)
			elseif
				distance <= config.HitboxRadius + SETTINGS.ContactRange
				and runTime >= mob.NextContactTime
				and not mob.State.Airborne -- zıplayan boss havadayken değmez
				and not frozen
			then
				mob.NextContactTime = runTime + SETTINGS.ContactDamageInterval
				ctx.DamagePlayer(
					target,
					config.ContactDamage,
					{ Owner = nil, SourceId = mob.TypeId, Mob = mob, MobUid = mob.Uid }
				)
			end
		end
		-- Davranış veya hasar mobu öldürmüş olabilir; dizi kaydı, geri sayım güvenli.
		i -= 1
		if i > pool.ActiveCount then
			i = pool.ActiveCount
		end
	end

	-- Hareketten sonra ızgarayı kur, itişmeyi uygula. Sorgular bir sonraki tick'e kadar bu ızgarayı kullanır.
	grid:Rebuild(pool.Active, pool.ActiveCount)
	separate()
	pushOutOfPlayers()
	-- Mob alanının dışına çıkan (atılma, itişme) alana geri alınır.
	if hasArea then
		local mobs = pool.Active
		for k = 1, pool.ActiveCount do
			local mob = mobs[k]
			local position = mob.Position
			if not inArea(position.X, position.Z) then
				mob.Position = confine(position)
			end
		end
	end

	-- Önce uçan mermiler ilerler, sonra silahlar yeni mermi atar (yeni mermi istemcideki gibi
	-- çıkış noktasından başlasın).
	projectiles:Step(dt, ctx.FindMobsInRadius, onProjectileHit, onProjectileEarlyEnd, onProjectileBounce)
	enemyShots:Step(dt, runPlayers, playerPositions, PLAYER_RADIUS, ctx.DamagePlayer, ProjectileReplicator.OnEnd)
	tickWeapons(dt)
	tickSouls(dt)
	-- XP en son: seviye atlatırsa duraklama bir sonraki tick'ten itibaren geçerli.
	orbs:Collect(runPlayers, playerPositions, pickupRange, onOrbCollected)

	MobReplicator.Flush(pool.Active, pool.ActiveCount)
	ProjectileReplicator.Flush()
	DamageReplicator.Flush()
	orbs:Flush()
	publishBoss()
end

local function onSimulation(frameDt: number)
	if not SwarmService.Running or SwarmService.Paused then
		return
	end
	accumulator = math.min(accumulator + frameDt, STEP * MAX_STEPS_PER_FRAME)
	while accumulator >= STEP and not SwarmService.Paused do
		accumulator -= STEP
		local started = os.clock()
		debug.profilebegin("Swarm.Tick") -- MicroProfiler'da görünür
		tick(STEP)
		debug.profileend()
		local elapsed = os.clock() - started
		perfTotal += elapsed
		perfTicks += 1
		if elapsed > perfMax then
			perfMax = elapsed
		end
	end
end

-- Herkese açık API -------------------------------------------------------------------------
SwarmService.Context = ctx

function SwarmService.StartRun(self: typeof(SwarmService), waveSetId: string?)
	self:StopRun()
	clearOut()
	director = WaveDirector.new(waveSetId or SETTINGS.DefaultWaveSet, nil, difficultyId)
	waveTime = 0
	waveSpeed = 1
	lastBossDeath = -math.huge
	table.clear(killedBosses)
	endlessHealth, endlessDamage, endlessRate = 1, 1, 1
	xpScale = 1
	wavesStopped = false
	midBossSlowUntil = 0
	spawnsPausedUntil = 0
	runTime = 0
	shownRunTime = 0
	ReplicatedStorage:SetAttribute("RunTime", 0)
	accumulator = 0
	self.Running = true
	for _, callback in runCallbacks do
		task.spawn(callback, true)
	end
	print(`[Swarm] Run başladı: {waveSetId or SETTINGS.DefaultWaveSet}, en fazla {SETTINGS.MaxMobs} mob`)
end

function SwarmService.StopRun(self: typeof(SwarmService))
	if not self.Running then
		return
	end
	self.Running = false
	cinematicToken += 1 -- süren sinematiğin bitişi artık bir şey yapmaz
	ReplicatedStorage:SetAttribute("BossCinematic", "")
	table.clear(pauseReasons)
	self:SetPaused(false)
	-- pool:Clear tek tek Despawn çağırmaz (Replicator'ı atlar); istemciye tek "temizle" yeter.
	pool:Clear()
	projectiles:Clear()
	enemyShots:Clear()
	table.clear(packs)
	table.clear(loadouts)
	for _, slot in SOUL_SLOTS do
		table.clear(soulCooldowns[slot])
		table.clear(shownCooldowns[slot])
		table.clear(soulRequests[slot])
		table.clear(soulUsed[slot])
	end
	table.clear(absorbShields)
	mobStatus:Clear()
	soulPassiveElapsed = 0
	for _, player in Players:GetPlayers() do
		player:SetAttribute("RunWeapons", nil)
		player:SetAttribute("SoulAbility", nil)
		player:SetAttribute("SoulSkillCooldown", nil)
		player:SetAttribute("SoulUltimateCooldown", nil)
		player:SetAttribute("SoulShield", nil)
		soulRuntime:Reset(player)
	end
	table.clear(soulRuntime.States) -- run'dan çıkmış oyuncularınki de
	orbs:Clear()
	orbs:Flush()
	MobReplicator.OnClear()
	MobReplicator.Flush(pool.Active, 0)
	table.clear(waveOf)
	clearOut()
	table.clear(activeBosses)
	publishBoss()
	director = nil
	for _, callback in runCallbacks do
		task.spawn(callback, false)
	end
	print("[Swarm] Run durdu")
end

-- Run sürerken dalga tablosunu değiştirir (Endless Night): yeni tablonun zamanları şu andan sayılır.
-- Eski dalgaların canlı mobları kalır ama yeni tablonun sınırlarına sayılmaz.
-- Haritanın doğma noktaları (MapService). Boş liste: oyuncunun etrafında halka.
function SwarmService.SetSpawnPoints(_self: typeof(SwarmService), points: { Vector3 }, boss: Vector3?)
	mobSpawns = table.clone(points)
	bossSpawn = boss
end

-- Mob alanı (XZ kutusu ya da Round ise daire); nil = sınırsız. Run başında, harita etkinleşince.
function SwarmService.SetMobArea(_self: typeof(SwarmService), area: Types.MapArea?)
	if area == nil then
		hasArea = false
		return
	end
	hasArea = true
	local half = area.Size / 2
	areaMinX, areaMaxX = area.Center.X - half.X, area.Center.X + half.X
	areaMinZ, areaMaxZ = area.Center.Z - half.Z, area.Center.Z + half.Z
	areaCenterX, areaCenterZ = area.Center.X, area.Center.Z
	areaRadius = if area.Round then math.min(half.X, half.Z) else 0
end

function SwarmService.StartWaveSet(_self: typeof(SwarmService), waveSetId: string)
	director = WaveDirector.new(waveSetId, nil, difficultyId)
	waveTime = 0
	wavesStopped = false
	table.clear(waveOf)
end

-- Dalga hızı (Endless Night x2): dalga saati ve doğuş hızı bu çarpanla akar. Run başında 1'e döner.
function SwarmService.SetWaveSpeed(_self: typeof(SwarmService), speed: number)
	waveSpeed = math.max(speed, 0)
end

-- Şu anki dalga tablosunun başından beri geçen dalga saati (sn; SetWaveSpeed ile hızlanır).
function SwarmService.GetWaveTime(_self: typeof(SwarmService)): number
	return waveTime
end

-- Endless Night çarpanları: mob canı (yeni doğanlar), oyuncuya gelen hasar, doğuş hızı.
function SwarmService.SetEndlessScale(_self: typeof(SwarmService), health: number, damage: number, rate: number)
	endlessHealth, endlessDamage, endlessRate = health, damage, rate
end

-- XP çarpanı (moblardan düşen XP); 0 = XP yok. Run başında 1'e döner.
function SwarmService.SetXpScale(_self: typeof(SwarmService), scale: number)
	xpScale = math.max(scale, 0)
end

-- Oyuncuyu ölmeden run'dan çıkarır (Endless Night çıkış portalı): izleyici olur, ölüm sayılmaz.
function SwarmService.Withdraw(_self: typeof(SwarmService), player: Player)
	outOfRun[player] = true
	player:SetAttribute("OutOfRun", true)
end

-- Zorluk modu: mob/boss canı, oyuncuya gelen hasar çarpanları ve bossların zorluk ayarları. Run başlamadan çağrılır.
function SwarmService.SetDifficulty(_self: typeof(SwarmService), mode: Types.DifficultyMode)
	difficultyHealth, difficultyDamage = mode.MobHealth, mode.MobDamage
	difficultyBossDamage = mode.BossDamage or mode.MobDamage
	difficultyBossHealth = mode.BossHealth or mode.MobHealth
	difficultyId = mode.Id
	BossRunner.SetDifficulty(mode)
end

-- Run'ın başından beri geçen süre (sn; duraklamada durur).
function SwarmService.GetRunTime(_self: typeof(SwarmService)): number
	return runTime
end

-- Sadece test: run saatini ileri alır (ör. boss zamanına atlamak için).
function SwarmService.SetRunTime(_self: typeof(SwarmService), time: number)
	local target = math.max(time, 0)
	waveTime = math.max(waveTime + target - runTime, 0)
	runTime = target
end

-- Canlı bosslar (tick'ler arasında değişir, saklamayın).
function SwarmService.GetBosses(_self: typeof(SwarmService)): { Types.Mob }
	return activeBosses
end

-- Canlı moblar: dizi ve geçerli uzunluk. Dizi tick'ler arasında değişir, saklamayın.
-- Test için: dalga doğuşunu durdurur/sürdürür (tek tip mobu ayrı denemek için).
function SwarmService.SetWavesStopped(_self: typeof(SwarmService), stopped: boolean)
	wavesStopped = stopped
end

-- Test için: dalgadan bağımsız mob doğurur (dalga sayacına girmez). position yoksa oyuncunun çevresinde doğar.
function SwarmService.SpawnTestMob(_self: typeof(SwarmService), mobId: string, position: Vector3?): Types.Mob?
	local config = Config.Mobs[mobId]
	if config == nil or pool:IsFull() or #runPlayers == 0 then
		return nil
	end
	local anchor = playerPositions[runPlayers[1]]
	if anchor == nil then
		return nil
	end
	local mob = pool:Spawn(mobId, position or mobSpawnPosition(config, anchor), mobMaxHealth(config), runTime)
	if mob then
		MobReplicator.OnSpawn(mob)
	end
	return mob
end

function SwarmService.GetActiveMobs(_self: typeof(SwarmService)): ({ Types.Mob }, number)
	return pool.Active, pool.ActiveCount
end

-- Oyuncuya silah ver (aynı silah varsa seviyesini ayarlar). Kart sistemi ve testler kullanır.
function SwarmService.GiveWeapon(_self: typeof(SwarmService), player: Player, weaponId: string, level: number?)
	assert(Config.Weapons[weaponId], `Bilinmeyen silah: {weaponId}`)
	local weapons = loadoutOf(player)
	for _, weapon in weapons do
		if weapon.Id == weaponId then
			weapon.Level = math.clamp(level or weapon.Level, 1, Config.Weapons[weaponId].MaxLevel)
			publishWeapons(player)
			return
		end
	end
	local maxLevel = Config.Weapons[weaponId].MaxLevel
	table.insert(weapons, WeaponBase.new(weaponId, player, math.clamp(level or 1, 1, maxLevel)))
	publishWeapons(player)
end

function SwarmService.GetWeapons(_self: typeof(SwarmService), player: Player): { WeaponBase.Weapon }
	return loadoutOf(player)
end

-- Silahı evrimleştirir (koşulları çağıran kontrol eder: WeaponBase:CanEvolve).
function SwarmService.EvolveWeapon(_self: typeof(SwarmService), player: Player, weaponId: string)
	for _, weapon in loadoutOf(player) do
		if weapon.Id == weaponId then
			weapon:Evolve()
			publishWeapons(player)
			return
		end
	end
end

-- Seviye atlama ekranı ve boss sinematiği için tüm run'ı durdurur/devam ettirir; karakterler de sabitlenir.
-- reason (varsayılan "Main"): her çağıran sadece kendi sebebini kaldırır; run, sebep kalmayınca sürer.
function SwarmService.SetPaused(self: typeof(SwarmService), pause: boolean, reason: string?)
	pauseReasons[reason or "Main"] = if pause then true else nil
	local paused = next(pauseReasons) ~= nil
	if self.Paused == paused then
		return
	end
	self.Paused = paused
	if paused then
		local now = os.clock()
		table.clear(pausedShields)
		for player, untilTime in shieldUntil do
			if untilTime > now then
				pausedShields[player] = untilTime - now
			end
		end
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") and not root.Anchored then
				root.Anchored = true
				table.insert(frozenRoots, root)
			end
		end
	else
		for _, root in frozenRoots do
			if root.Parent then
				root.Anchored = false
			end
		end
		table.clear(frozenRoots)
		local now = os.clock()
		for player, left in pausedShields do
			if player.Parent then
				shieldUntil[player] = math.max(shieldUntil[player] or 0, now + left)
			end
		end
		table.clear(pausedShields)
		accumulator = 0
	end
end

-- Takım XP'si toplandığında (orb). Senkron çağrılır; uzun iş yapmayın.
function SwarmService.OnXpCollected(_self: typeof(SwarmService), callback: XpCallback)
	table.insert(xpCallbacks, callback)
end

-- Run başlayınca true, bitince false ile çağrılır.
-- Oyuncu run'da mı: karakteri canlı ve bu run'da ölmemiş.
function SwarmService.IsInRun(_self: typeof(SwarmService), player: Player): boolean
	if outOfRun[player] then
		return false
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

-- Oyuncu run sırasında ölünce çağrılır.
function SwarmService.OnPlayerOut(_self: typeof(SwarmService), callback: (player: Player) -> ())
	table.insert(outCallbacks, callback)
end

-- Boss sinematiği sürüyor mu (run o sırada durur; seviye atlama turu sinematik bitince başlar).
function SwarmService.InCinematic(_self: typeof(SwarmService)): boolean
	return pauseReasons.Cinematic == true
end

-- Boss sinematiği bitince çağrılır (run hâlâ sürüyorsa).
function SwarmService.OnCinematicEnded(_self: typeof(SwarmService), callback: () -> ())
	table.insert(cinematicEndedCallbacks, callback)
end

-- Boss doğunca, giriş sinematiği bittikten sonra çağrılır (analitik, ana boss bedava seviyesi).
function SwarmService.OnBossSpawned(_self: typeof(SwarmService), callback: (bossId: string) -> ())
	table.insert(bossCallbacks, callback)
end

-- Oyuncu duration sn hasar almaz (kalkan). Var olan daha uzun kalkanı kısaltmaz.
function SwarmService.Shield(_self: typeof(SwarmService), player: Player, duration: number)
	shieldUntil[player] = math.max(shieldUntil[player] or 0, os.clock() + duration)
end

-- Ölen oyuncuyu run'a geri alır (diriltme). Karakteri çağıran yeniden yükler.
function SwarmService.Revive(_self: typeof(SwarmService), player: Player)
	outOfRun[player] = nil
	player:SetAttribute("OutOfRun", nil)
	clearAbsorb(player)
end

function SwarmService.OnRunChanged(_self: typeof(SwarmService), callback: RunCallback)
	table.insert(runCallbacks, callback)
end

-- Oyuncunun run'a başladığı silahı veren fonksiyon (MatchService kurar, profildeki EquippedWeapon).
function SwarmService.SetStartingWeaponProvider(_self: typeof(SwarmService), provider: WeaponProvider)
	startingWeaponProvider = provider
end

-- Kuşanılan Soul'u veren fonksiyon (SoulService kurar). Yetenek run'da bununla çalışır.
function SwarmService.SetSoulProvider(_self: typeof(SwarmService), provider: SoulProvider)
	soulProvider = provider
end

-- Takım arkadaşını dirilten fonksiyon (MatchService kurar; Soul ultisi kullanır). Tick içinde çağrılır: beklememeli.
function SwarmService.SetBuffHandler(_self: typeof(SwarmService), handler: SoulRuntime.BuffHandler)
	buffHandler = handler
end

function SwarmService.SetReviveProvider(_self: typeof(SwarmService), provider: ReviveProvider)
	reviveProvider = provider
end

-- Oyuncunun Q / ulti isteği. Bir sonraki tick'te, yetenek hazırsa çalışır; duraklamada yok sayılır.
function SwarmService.RequestSoulCast(self: typeof(SwarmService), player: Player, slot: "Skill" | "Ultimate")
	if self.Running and not self.Paused and self:IsInRun(player) then
		soulRequests[slot][player] = true
	end
end

-- Tek başına düşen oyuncunun kendini dirilten ultisi (SelfRevive) varsa ve kullanılmadıysa hakkını harcayıp döner.
-- Oyuncunun ulti sahnesini oynatır (sadece kendisi görür).
function SwarmService.PlaySoulScene(_self: typeof(SwarmService), player: Player)
	local soulId = soulProvider and soulProvider(player)
	if soulId then
		SoulSound.Play(player, soulId, "Ultimate", ctx)
		Remotes.SoulScene:FireClient(player, soulId)
	end
end

function SwarmService.UseSelfRevive(_self: typeof(SwarmService), player: Player): Types.SoulAbility?
	local soulId = soulProvider and soulProvider(player)
	local ultimate = soulId and Config.Souls[soulId] and Config.Souls[soulId].Ultimate
	if not (ultimate and ultimate.SelfRevive) or soulUsed.Ultimate[player.UserId] then
		return nil
	end
	soulUsed.Ultimate[player.UserId] = true
	soulActivations += 1
	return ultimate
end

-- Test için: run başından beri Soul yeteneği kaç kez çalıştı.
function SwarmService.GetSoulActivations(_self: typeof(SwarmService)): number
	return soulActivations
end

-- Oyuncu statlarını veren fonksiyon (StatService kurar). Sıcak döngüde çağrılır: önbellekli olmalı.
function SwarmService.SetStatsProvider(_self: typeof(SwarmService), provider: StatsProvider)
	statsProvider = provider
end

function SwarmService.OnMobKilled(_self: typeof(SwarmService), callback: KilledCallback)
	table.insert(killedCallbacks, callback)
end

-- Son çağrıdan beri ölçülen tick süreleri; çağrı pencereyi sıfırlar.
function SwarmService.TakePerf(_self: typeof(SwarmService)): Perf
	local perf: Perf = {
		ActiveMobs = pool.ActiveCount,
		ActiveProjectiles = projectiles.ActiveCount,
		TickAvgMs = perfTicks > 0 and perfTotal / perfTicks * 1000 or 0,
		TickMaxMs = perfMax * 1000,
		Ticks = perfTicks,
		Reused = pool.Reused,
		Spawned = pool.NextUid,
		BytesSent = MobReplicator.TakeBytesSent() + ProjectileReplicator.TakeBytesSent() + orbs:TakeBytesSent(),
	}
	perfTotal, perfMax, perfTicks = 0, 0, 0
	return perf
end

function SwarmService:Init()
	RunService.PostSimulation:Connect(onSimulation)
end

function SwarmService:Start()
	-- Run'ı MatchService başlatır/durdurur; burada sadece geç gelen oyuncuya mevcut durum gider.
	Players.PlayerAdded:Connect(function(player)
		if self.Running then
			MobReplicator.SendFullState(player, pool.Active, pool.ActiveCount)
			orbs:SendFullState(player)
		end
	end)
	local function watchCharacter(player: Player, character: Model)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid and humanoid:IsA("Humanoid") then
			humanoid.Died:Connect(function()
				if self.Running and not outOfRun[player] then
					outOfRun[player] = true
					player:SetAttribute("OutOfRun", true)
					for _, callback in outCallbacks do
						task.spawn(callback, player)
					end
				end
			end)
		end
	end
	local function watchPlayer(player: Player)
		player.CharacterAdded:Connect(function(character)
			refreshGroundFilter()
			watchCharacter(player, character)
		end)
		if player.Character then
			task.spawn(watchCharacter, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(watchPlayer)
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		outOfRun[player] = nil
		shieldUntil[player] = nil
		loadouts[player] = nil
		for _, slot in SOUL_SLOTS do
			soulCooldowns[slot][player] = nil
			shownCooldowns[slot][player] = nil
			soulRequests[slot][player] = nil
		end
		absorbShields[player] = nil
		soulSources[player] = nil
		soulRuntime.Buffs[player] = nil
		groundY[player] = nil
		task.defer(refreshGroundFilter)
	end)
	refreshGroundFilter()
end

return SwarmService
