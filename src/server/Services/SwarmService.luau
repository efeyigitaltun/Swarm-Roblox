--!strict
-- Swarm motoru: mob havuzu, sabit adımlı sunucu döngüsü (varsayılan 15 Hz), dalga doğuşu,
-- mob hareketi ve temas hasarı. İçerik modüllerine verilen Context burada doldurulur.
--
-- Hasar (stat çarpanı + krit) ve mermiler (F1-6) de burada: silahlar her tick ateşler,
-- mermiler sunucuda simüle edilir, istemciye sadece görsel gider.
--
-- Bilinçli olarak basit tutulanlar:
--   * Statlar sadece taban değer -> F1-8.
--   * Her oyuncu run başında Config.Swarm.DefaultWeapon ile başlar -> F1-9 (lobi/profil).
--   * Run, ilk oyuncu gelince otomatik başlar -> F1-9 / F2-4 run akışı.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Content = require(ServerScriptService.Server.Core.Content)
local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)
local MobPool = require(ServerScriptService.Server.Swarm.MobPool)
local MobReplicator = require(ServerScriptService.Server.Net.MobReplicator)
local ProjectileReplicator = require(ServerScriptService.Server.Net.ProjectileReplicator)
local ProjectileSystem = require(ServerScriptService.Server.Swarm.ProjectileSystem)
local SpatialGrid = require(ServerScriptService.Server.Swarm.SpatialGrid)
local WaveDirector = require(ServerScriptService.Server.Swarm.WaveDirector)

local SETTINGS = Config.Swarm
local STEP = 1 / SETTINGS.TickRate
local PLAYER_RADIUS = 1 -- karakter gövdesinin yaklaşık yarıçapı (stud)
local MAX_STEPS_PER_FRAME = 3 -- sunucu takılırsa bir karede en fazla bu kadar tick yetiştir

export type KilledCallback = (mob: Types.Mob, source: Types.DamageSource) -> ()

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
}

-- Run durumu ------------------------------------------------------------------------
local pool = MobPool.new(SETTINGS.MaxMobs)
local grid = SpatialGrid.new(SETTINGS.GridCellSize)
local projectiles = ProjectileSystem.new(SETTINGS.MaxProjectiles)
local loadouts: { [Player]: { WeaponBase.Weapon } } = {}
local director: WaveDirector.WaveDirector? = nil
local waveOf: { [Types.Mob]: number } = {}
local runTime = 0
local accumulator = 0
local random = Random.new()
local killedCallbacks: { KilledCallback } = {}

-- Her tick yeniden doldurulan, tekrar kullanılan tablolar (döngüde tablo yaratmamak için).
local runPlayers: { Player } = {}
local playerPositions: { [Player]: Vector3 } = {}

-- Performans ölçümü (son pencere)
local perfTotal, perfMax, perfTicks = 0, 0, 0

-- Yardımcılar --------------------------------------------------------------------------
local function refreshPlayers()
	table.clear(runPlayers)
	table.clear(playerPositions)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
			table.insert(runPlayers, player)
			playerPositions[player] = root.Position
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

local function ringPosition(center: Vector3): Vector3
	local angle = random:NextNumber() * math.pi * 2
	local radius = random:NextNumber(SETTINGS.SpawnRadiusMin, SETTINGS.SpawnRadiusMax)
	return Vector3.new(center.X + math.cos(angle) * radius, center.Y, center.Z + math.sin(angle) * radius)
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

local function killMob(mob: Types.Mob, source: Types.DamageSource)
	for _, callback in killedCallbacks do
		task.spawn(callback, mob, source)
	end
	-- TODO (F1-7): XP orb'u ve altın düşürme.
	removeMob(mob)
end

-- Context: içerik modüllerinin motora tek erişim yolu -----------------------------------
local function getStats(_player: Player): Types.Stats
	return Config.PlayerStats -- TODO (F1-8): kart + ekipman + Soul
end

local ctx: Types.Context = {
	FindNearestMob = function(position, range)
		return grid:FindNearest(position, range)
	end,
	FindMobsInRadius = function(position, radius, out)
		return grid:QueryRadius(position, radius, out)
	end,
	DealDamage = function(mob, baseDamage, source)
		if not mob.Alive then
			return 0
		end
		local damage = math.max(baseDamage, 0)
		-- Oyuncu kaynaklı hasar: Damage statı ve krit SADECE burada uygulanır.
		local owner = source.Owner
		if owner then
			local stats = getStats(owner)
			damage *= math.max(1 + (stats.Damage or 0), 0)
			if random:NextNumber() < (stats.CritChance or 0) then
				damage *= math.max(stats.CritDamage or 1, 1)
			end
		end
		mob.Health -= damage
		if mob.Health <= 0 then
			killMob(mob, source)
		end
		return damage
	end,
	DamagePlayer = function(player, baseDamage, _source)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid == nil or humanoid.Health <= 0 then
			return
		end
		local reduction = math.clamp(Config.PlayerStats.DamageReduction, 0, 0.9)
		humanoid:TakeDamage(baseDamage * (1 - reduction))
	end,
	SpawnProjectile = function(spec, source)
		local p = projectiles:Spawn(spec, source)
		if p then
			ProjectileReplicator.OnSpawn(p.Id, spec.VisualId, spec.Origin, p.DirX, p.DirZ, p.Speed, spec.Range)
		end
	end,
	SpawnEffect = function(spec)
		ProjectileReplicator.OnEffect(spec.EffectId, spec.Position, spec.Radius)
	end,
	GetStats = getStats,
	GetPlayerPosition = function(player)
		return playerPositions[player]
	end,
	GetPlayers = function()
		return runPlayers
	end,
	Now = function()
		return runTime
	end,
}

-- Doğuş --------------------------------------------------------------------------------
local function spawnFromWave(mobId: string, waveIndex: number): boolean
	if pool:IsFull() or #runPlayers == 0 then
		return false
	end
	local anchor = runPlayers[random:NextInteger(1, #runPlayers)]
	local config = Config.Mobs[mobId]
	local mob = pool:Spawn(mobId, ringPosition(playerPositions[anchor]), config.MaxHealth, runTime)
	if mob == nil then
		return false
	end
	waveOf[mob] = waveIndex
	MobReplicator.OnSpawn(mob)
	return true
end

-- Tick ---------------------------------------------------------------------------------
local function chase(mob: Types.Mob, config: Types.MobConfig, dt: number)
	local target, targetPos, distance = nearestPlayer(mob.Position)
	if target == nil or targetPos == nil then
		return
	end
	mob.TargetUserId = target.UserId
	-- Oyuncunun içine girmesin: Hitbox kenarı oyuncuya değince durur. (Mobların birbirini itmesi F1-3.)
	local remaining = distance - config.HitboxRadius - PLAYER_RADIUS
	if remaining > 1e-3 then
		local step = math.min(config.MoveSpeed * dt, remaining) / distance
		local p = mob.Position
		mob.Position = Vector3.new(p.X + (targetPos.X - p.X) * step, targetPos.Y, p.Z + (targetPos.Z - p.Z) * step)
	end
end

-- Mobların birbirinin içine girmesini engeller: XZ'de çakışan her çifti, çakışmanın
-- SeparationStrength kadarıyla iki yana iter. Sadece komşu 3x3 kareye bakar.
-- SeparationIterations kez tekrarlanır: kalabalıkta arkadakilerin baskısını öndekilere yayar.
local radiusOf: { [Types.Mob]: number } = {}

local function separatePass(strength: number)
	local active = pool.Active
	for i = 1, pool.ActiveCount do
		local mob = active[i]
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

local function separate()
	local active = pool.Active
	table.clear(radiusOf)
	for i = 1, pool.ActiveCount do
		local mob = active[i]
		radiusOf[mob] = Config.Mobs[mob.TypeId].HitboxRadius
	end
	local strength = SETTINGS.SeparationStrength * 0.5 -- çakışma iki moba paylaştırılır
	for _ = 1, SETTINGS.SeparationIterations do
		separatePass(strength)
	end
end

-- Mermiler ve silahlar -------------------------------------------------------------------
local function onProjectileHit(p: ProjectileSystem.Projectile, mob: Types.Mob)
	ctx.DealDamage(mob, p.Damage, p.Source)
end

local function onProjectileEarlyEnd(p: ProjectileSystem.Projectile)
	ProjectileReplicator.OnEnd(p.Id)
end

local function tickWeapons(dt: number)
	for _, player in runPlayers do
		local weapons = loadouts[player]
		if weapons == nil then
			weapons = { WeaponBase.new(SETTINGS.DefaultWeapon, player, 1) }
			loadouts[player] = weapons
		end
		for _, weapon in weapons :: { WeaponBase.Weapon } do
			weapon:Tick(dt, ctx)
		end
	end
end

local function tick(dt: number)
	runTime += dt
	refreshPlayers()
	if #runPlayers == 0 then
		return
	end

	local activeDirector = director
	if activeDirector then
		activeDirector:Step(runTime, dt, spawnFromWave)
	end

	local active = pool.Active
	local i = pool.ActiveCount
	while i >= 1 do
		local mob = active[i]
		local config = Config.Mobs[mob.TypeId]
		local behavior = Content.Mobs[mob.TypeId]
		if behavior then
			behavior.Tick(mob, mob.State, config, ctx, dt)
		else
			chase(mob, config, dt)
		end

		local target, targetPos, distance = nearestPlayer(mob.Position)
		if target and targetPos then
			if distance > SETTINGS.DespawnDistance then
				-- Çok geride kaldı: silmek yerine oyuncunun etrafına geri al.
				mob.Position = ringPosition(targetPos)
			elseif distance <= config.HitboxRadius + SETTINGS.ContactRange and runTime >= mob.NextContactTime then
				mob.NextContactTime = runTime + SETTINGS.ContactDamageInterval
				ctx.DamagePlayer(target, config.ContactDamage, { Owner = nil, SourceId = mob.TypeId })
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

	-- Önce uçan mermiler ilerler, sonra silahlar yeni mermi atar (yeni mermi istemcideki gibi
	-- çıkış noktasından başlasın).
	projectiles:Step(dt, ctx.FindMobsInRadius, onProjectileHit, onProjectileEarlyEnd)
	tickWeapons(dt)

	MobReplicator.Flush(pool.Active, pool.ActiveCount)
	ProjectileReplicator.Flush()
end

local function onSimulation(frameDt: number)
	if not SwarmService.Running then
		return
	end
	accumulator = math.min(accumulator + frameDt, STEP * MAX_STEPS_PER_FRAME)
	while accumulator >= STEP do
		accumulator -= STEP
		local started = os.clock()
		tick(STEP)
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
	director = WaveDirector.new(waveSetId or SETTINGS.DefaultWaveSet)
	runTime = 0
	accumulator = 0
	self.Running = true
	print(`[Swarm] Run başladı: {waveSetId or SETTINGS.DefaultWaveSet}, en fazla {SETTINGS.MaxMobs} mob`)
end

function SwarmService.StopRun(self: typeof(SwarmService))
	if not self.Running then
		return
	end
	self.Running = false
	-- pool:Clear tek tek Despawn çağırmaz (Replicator'ı atlar); istemciye tek "temizle" yeter.
	pool:Clear()
	projectiles:Clear()
	table.clear(loadouts)
	MobReplicator.OnClear()
	MobReplicator.Flush(pool.Active, 0)
	table.clear(waveOf)
	director = nil
	print("[Swarm] Run durdu")
end

-- Canlı moblar: dizi ve geçerli uzunluk. Dizi tick'ler arasında değişir, saklamayın.
function SwarmService.GetActiveMobs(_self: typeof(SwarmService)): ({ Types.Mob }, number)
	return pool.Active, pool.ActiveCount
end

-- Oyuncuya silah ver (aynı silah varsa seviyesini ayarlar). Kart sistemi (F1-7) ve testler kullanır.
function SwarmService.GiveWeapon(_self: typeof(SwarmService), player: Player, weaponId: string, level: number?)
	assert(Config.Weapons[weaponId], `Bilinmeyen silah: {weaponId}`)
	local weapons = loadouts[player]
	if weapons == nil then
		weapons = {}
		loadouts[player] = weapons
	end
	for _, weapon in weapons :: { WeaponBase.Weapon } do
		if weapon.Id == weaponId then
			weapon.Level = math.clamp(level or weapon.Level, 1, Config.Weapons[weaponId].MaxLevel)
			return
		end
	end
	local maxLevel = Config.Weapons[weaponId].MaxLevel
	table.insert(
		weapons :: { WeaponBase.Weapon },
		WeaponBase.new(weaponId, player, math.clamp(level or 1, 1, maxLevel))
	)
end

function SwarmService.GetWeapons(_self: typeof(SwarmService), player: Player): { WeaponBase.Weapon }
	return loadouts[player] or {}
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
		BytesSent = MobReplicator.TakeBytesSent() + ProjectileReplicator.TakeBytesSent(),
	}
	perfTotal, perfMax, perfTicks = 0, 0, 0
	return perf
end

function SwarmService:Init()
	RunService.PostSimulation:Connect(onSimulation)
end

function SwarmService:Start()
	-- Prototip: ilk oyuncu gelince run başlar, son oyuncu çıkınca durur. (F1-9 / F2-4 değiştirecek)
	if workspace:GetAttribute("SwarmAutoRun") == false then
		return
	end
	Players.PlayerAdded:Connect(function(player)
		if self.Running then
			MobReplicator.SendFullState(player, pool.Active, pool.ActiveCount)
		end
	end)
	local function onPlayersChanged()
		local count = #Players:GetPlayers()
		if count > 0 and not self.Running then
			self:StartRun()
		elseif count == 0 and self.Running then
			self:StopRun()
		end
	end
	Players.PlayerAdded:Connect(onPlayersChanged)
	Players.PlayerRemoving:Connect(function(player)
		loadouts[player] = nil
		task.defer(onPlayersChanged)
	end)
	onPlayersChanged()
end

return SwarmService
