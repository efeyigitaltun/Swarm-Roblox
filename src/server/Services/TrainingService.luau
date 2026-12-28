--!strict
-- Lobideki antrenman alanı (Config/Training). Sadece lobi sunucusunda çalışır.
--
--   * Dojo bölgesine giren oyuncu boş alana ışınlanır; alandaki herkes "antrenmanda" sayılır (üyelik sadece
--     konuma bakar: menüden başka yere ışınlanan, ölen ya da çıkan oyuncunun denemesi kendiliğinden biter).
--   * Oyuncu ekrandan (TrainingGui) istediği silahı ve seviyeyi seçer: bütün silahlar ve evrimler açıktır,
--     kayda hiçbir şey yazılmaz, ödül ve XP yoktur.
--   * Silah davranışları run'dakiyle aynıdır (Core/WeaponBase, server/Weapons): burada sadece tek kuklalı,
--     sade bir Context verilir. Hasar kuralları Core/PlayerAttack'tan, yani run'dakiyle aynı; oyuncunun
--     lobideki statları (ekipman, Soul, pasif ağaç) uygulanır, run kartları yoktur.
--   * Soul da aynı ekrandan denenir (sahip olunmayanlar dahil): pasifi, Q'su, ultisi ve Tier statları
--     run'daki davranış modülüyle (server/Souls) çalışır, kayıttaki kuşanılan Soul değişmez. Başta oyuncunun
--     kuşandığı Soul seçilidir. Run'da bir kez olan ulti burada OncePerRunCooldown sonra yeniden hazır olur.
--   * Oyuncu isterse kukla ona vurur: can yenileme, kalkan ve dirilme böyle görülür. Alanda kimse ölmez:
--     canı biten oyuncu ultisi dirilten bir Soul ise onunla dirilir, değilse canı dolar.
--   * Kukla ortaktır ama herkes kendi hasarını görür: uçan sayılar DamageNumbers, DPS ve toplam TrainingStats.
--
-- Alan: Workspace.Lobby.TrainingArena (Kişi 3'ün Model'i; pivotu zeminin ortasında, içinde "Dummy") varsa o,
-- yoksa yer tutucu zemin ve kukla. Workspace.Lobby'nin içinde olduğu için run'a geçince onunla birlikte gizlenir.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local StatCalculator = require(ReplicatedStorage.Shared.Stats.StatCalculator)
local Types = require(ReplicatedStorage.Shared.Types)
local Behaviors = require(ServerScriptService.Server.Core.Behaviors)
local Content = require(ServerScriptService.Server.Core.Content)
local MobStatus = require(ServerScriptService.Server.Core.MobStatus)
local PlayerDash = require(ServerScriptService.Server.Core.PlayerDash)
local PlayerAttack = require(ServerScriptService.Server.Core.PlayerAttack)
local ServerRole = require(ServerScriptService.Server.Core.ServerRole)
local SoulRuntime = require(ServerScriptService.Server.Core.SoulRuntime)
local SoulSound = require(ServerScriptService.Server.Core.SoulSound)
local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)
local WeaponMastery = require(ServerScriptService.Server.Core.WeaponMastery)
local DamageReplicator = require(ServerScriptService.Server.Net.DamageReplicator)
local ProjectileReplicator = require(ServerScriptService.Server.Net.ProjectileReplicator)
local ProjectileSystem = require(ServerScriptService.Server.Swarm.ProjectileSystem)
local SpatialGrid = require(ServerScriptService.Server.Swarm.SpatialGrid)
local DataService = require(ServerScriptService.Server.Services.DataService)
local LobbyService = require(ServerScriptService.Server.Services.LobbyService)
local SecurityService = require(ServerScriptService.Server.Services.SecurityService)
local SoulService = require(ServerScriptService.Server.Services.SoulService)
local StatService = require(ServerScriptService.Server.Services.StatService)

local SETTINGS = Config.Training
local STEP = 1 / Config.Swarm.TickRate
local MAX_STEPS_PER_FRAME = 3
local CHECK_INTERVAL = 0.25 -- sn; bölge ve alan kontrolü (her kare gerekmez)
local LEAVE_DELAY = 1 -- sn; ışınlanırken istemciden gelen eski konum denemeyi bitirmesin
local ROOT_HEIGHT = 3 -- karakter kökünün zeminden yüksekliği (kuklanın vuruş noktası da burada)
local ARENA_HEIGHT = 60 -- alan üyeliği: zeminden en fazla bu kadar yukarısı ya da aşağısı
local FALL_DEPTH = 15 -- zeminin bu kadar altına düşen oyuncu geri konur
local BUCKETS = math.max(math.ceil(SETTINGS.DpsWindow / SETTINGS.StatsInterval), 1)

local SOUL_PASSIVE_STEP = 0.5 -- sn; run'daki aralık (SwarmService)

type Selection = { WeaponId: string, Level: number, SoulId: string?, SoulTier: number }

type SoulSlot = "Skill" | "Ultimate"
local SOUL_SLOTS: { SoulSlot } = { "Skill", "Ultimate" }

type Trainee = {
	Weapon: WeaponBase.Weapon,
	OutsideSince: number?, -- alanın dışında görülmeye başladığı an
	-- DPS penceresi: her kova StatsInterval sn'lik hasar (halka dizi).
	Buckets: { number },
	Bucket: number,
	FirstHit: number?, -- sıfırlamadan sonraki ilk vuruş (antrenman saati)
	Total: number,
	Best: number,
	SentDps: number,
	SentTotal: number,
	-- Denenen Soul.
	SoulId: string?,
	SoulTier: number,
	SoulSource: Types.DamageSource?,
	Cooldowns: { [SoulSlot]: number }, -- hazır olmasına kalan süre
	ShownCooldowns: { [SoulSlot]: number }, -- istemciye yazılan tam saniye
	Requests: { [SoulSlot]: boolean },
	-- Kuklanın vuruşları (antrenman saatiyle).
	DummyHits: boolean,
	NextHit: number,
	ProtectedUntil: number,
	Shield: number, -- emici kalkan; oyuncunun "SoulShield" niteliği istemci için
	ShieldUntil: number,
	-- Can çalmanın saniyelik penceresi (run'daki gibi silahınki ve statınki ayrı).
	WeaponSteal: { Start: number, Healed: number },
	StatSteal: { Start: number, Healed: number },
}

local TrainingService = {
	Name = "TrainingService",
}

local trainees: { [Player]: Trainee } = {}
local traineeList: { Player } = {} -- görsellerin gittiği oyuncular (ProjectileReplicator)
local selections: { [Player]: Selection } = {} -- son denenen silah; alana yeniden girince hatırlanır
local insideZone: { [Player]: boolean } = {} -- bölgeye girişte bir kez ışınlanır
local readyAt: { [Player]: number } = {} -- bölge bu ana kadar yeniden ışınlamaz
-- "Çık"tan sonra bu ana kadar denemeye alınmaz: istemciden gelen eski konum hâlâ alanın içinde olabilir.
local noJoinUntil: { [Player]: number } = {}

-- Tick'te yeniden kullanılan tablolar.
local positions: { [Player]: Vector3 } = {}
local facing: { [Player]: Vector3 } = {}

local center = SETTINGS.ArenaPosition
local dummyPosition = center + SETTINGS.DummyOffset
local half = SETTINGS.ArenaSize / 2
local trainTime = 0
local accumulator = 0
local checkAccumulator = 0
local statsAccumulator = 0
local soulPassiveElapsed = 0
local random = Random.new()

local projectiles = ProjectileSystem.new(Config.Swarm.MaxProjectiles)
local grid = SpatialGrid.new(Config.Swarm.GridCellSize)
local dummy: Types.Mob = {
	Slot = 1,
	Uid = 1,
	TypeId = SETTINGS.DummyMobId,
	Position = dummyPosition,
	Health = 1,
	MaxHealth = 1,
	TargetUserId = nil,
	Alive = true, -- hiç ölmez: hasar canından düşülmez
	SpawnTime = 0,
	NextContactTime = 0,
	State = {},
}

-- Context: silah modüllerinin motora erişim yolu ---------------------------------------------
local function getStats(player: Player): Types.Stats
	return StatService:Get(player)
end

local function nothing() end

local function humanoidOf(player: Player): Humanoid?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return if humanoid and humanoid.Health > 0 then humanoid else nil
end

local function setShield(player: Player, trainee: Trainee, amount: number)
	trainee.Shield = amount
	player:SetAttribute("SoulShield", if amount > 0 then amount else nil)
end

-- İyileştirir (MaxHealth'i geçmez); gerçek iyileşen miktarı döner.
local function heal(player: Player, amount: number): number
	local humanoid = humanoidOf(player)
	if trainees[player] == nil or humanoid == nil or amount <= 0 then
		return 0
	end
	local healed = math.max(math.min(amount, humanoid.MaxHealth - humanoid.Health), 0)
	if healed > 0 then
		humanoid.Health += healed
	end
	return healed
end

local function lifeSteal(window: { Start: number, Healed: number }, player: Player, amount: number, perSecond: number)
	if trainTime - window.Start >= 1 then
		window.Start, window.Healed = trainTime, 0
	end
	window.Healed += heal(player, math.min(amount, perSecond - window.Healed))
end

local ctx: Types.Context -- aşağıda dolar

-- Canı biten oyuncu: ultisi kendini diriltiyorsa ve hazırsa run'daki gibi onunla, değilse dolu canla devam eder.
local function onDown(player: Player, trainee: Trainee, humanoid: Humanoid)
	setShield(player, trainee, 0)
	local soul = trainee.SoulId and Config.Souls[trainee.SoulId]
	local ultimate = soul and soul.Ultimate
	if ultimate and ultimate.SelfRevive and trainee.Cooldowns.Ultimate <= 0 then
		trainee.Cooldowns.Ultimate = SETTINGS.OncePerRunCooldown
		trainee.ProtectedUntil = trainTime + (ultimate.ReviveProtection or 0)
		humanoid.Health = humanoid.MaxHealth * (ultimate.ReviveHealth or 1)
		SoulSound.Play(player, trainee.SoulId :: string, "Ultimate", ctx)
		Remotes.Notice:FireClient(player, "UI.Notice.TrainingRevived")
	else
		trainee.ProtectedUntil = trainTime + SETTINGS.DownProtection
		humanoid.Health = humanoid.MaxHealth
		Remotes.Notice:FireClient(player, "UI.Notice.TrainingDown")
	end
end

local soulRuntime = SoulRuntime.new(function(player: Player): (string?, number)
	local trainee = trainees[player]
	if trainee then
		return trainee.SoulId, trainee.SoulTier
	end
	return nil, 1
end, function(player, id, bonuses)
	StatService:SetBuff(player, id, bonuses)
end)
local mobStatus = MobStatus.new()

-- Atılan oyuncu alanın dışına çıkmasın (dışarı çıkmak antrenmanı bitirir).
local DASH_MARGIN = 3
local function confine(position: Vector3): Vector3
	local reach = half - DASH_MARGIN
	return Vector3.new(
		math.clamp(position.X, center.X - reach, center.X + reach),
		position.Y,
		math.clamp(position.Z, center.Z - reach, center.Z + reach)
	)
end

ctx = {
	FindNearestMob = function(position, range)
		return grid:FindNearest(position, range)
	end,
	FindMobsInRadius = function(position, radius, out)
		return grid:QueryRadius(position, radius, out)
	end,
	DealDamage = function(mob, baseDamage, source)
		local owner = source.Owner
		local trainee = owner and trainees[owner]
		if owner == nil or trainee == nil then
			return 0
		end
		local stats = getStats(owner)
		local damage, crit = PlayerAttack.Roll(
			math.max(baseDamage, 0)
				* soulRuntime:DamageDealt(owner, mob, source, ctx)
				* MobStatus.DamageTaken(mob, trainTime)
				* WeaponMastery.Factor(owner, source.SourceId),
			stats,
			mob.TypeId,
			random
		)
		if crit then
			damage *= soulRuntime:CritDealt(owner, ctx)
		end
		DamageReplicator.OnHit(owner, mob, damage, crit)
		trainee.FirstHit = trainee.FirstHit or trainTime
		trainee.Buckets[trainee.Bucket] += damage
		trainee.Total += damage
		trainee.Best = math.max(trainee.Best, damage)
		if source.LifeSteal and damage > 0 then
			lifeSteal(trainee.WeaponSteal, owner, source.LifeSteal, source.LifeStealPerSecond or math.huge)
		end
		if (stats.LifeSteal or 0) > 0 and damage > 0 then
			lifeSteal(trainee.StatSteal, owner, damage * stats.LifeSteal, Config.StatRules.LifeStealPerSecond)
		end
		if damage > 0 and not mobStatus.Ticking then
			soulRuntime:OnHit(owner, mob, source, ctx)
		end
		return damage
	end,
	SpawnProjectile = function(spec, source)
		if source.Owner then
			PlayerAttack.PrepareProjectile(spec, getStats(source.Owner))
		end
		local p = projectiles:Spawn(spec, source)
		if p then
			ProjectileReplicator.OnSpawn(p.Id, spec.VisualId, spec.Origin, p.DirX, p.DirZ, p.Speed, spec.Range)
		end
	end,
	SpawnEffect = function(spec)
		local anchor = spec.Anchor
		local anchorPosition = if anchor then positions[anchor] else nil
		if anchor and anchorPosition then
			ProjectileReplicator.OnAttachedEffect(
				spec.EffectId,
				anchor.UserId,
				spec.Position - anchorPosition,
				spec.Radius
			)
		else
			ProjectileReplicator.OnEffect(spec.EffectId, spec.Position, spec.Radius)
		end
	end,
	DrawOrbit = ProjectileReplicator.OnOrbit,
	PlaySound = function(owner, name)
		ProjectileReplicator.OnSound(name, if owner then owner.UserId else 0)
	end,
	GetStats = getStats,
	GetPlayerPosition = function(player)
		return positions[player]
	end,
	GetPlayerFacing = function(player)
		return facing[player]
	end,
	GetPlayers = function()
		return traineeList
	end,
	Now = function()
		return trainTime
	end,
	-- Hasar azaltma, kaçınma ve kalkan run'daki gibi (SwarmService); zorluk çarpanı ve yansıtma yoktur.
	DamagePlayer = function(player, baseDamage, source)
		local trainee = trainees[player]
		local humanoid = humanoidOf(player)
		if trainee == nil or humanoid == nil or trainTime < trainee.ProtectedUntil then
			return
		end
		local stats = getStats(player)
		if random:NextNumber() < soulRuntime:DodgeChance(player, stats.DodgeChance or 0, ctx) then
			soulRuntime:OnDodge(player, ctx)
			return
		end
		if soulRuntime:BlocksHit(player, source, ctx) then
			return
		end
		local taken = baseDamage
			* (1 - math.max(stats.DamageReduction or 0, 0))
			* soulRuntime:DamageTaken(player, source, ctx)
		if trainee.Shield > 0 then
			local absorbed = math.min(trainee.Shield, taken)
			setShield(player, trainee, trainee.Shield - absorbed)
			taken -= absorbed
		end
		if taken <= 0 then
			return
		elseif taken < humanoid.Health then
			humanoid.Health -= taken
		else
			local protection = soulRuntime:SurvivesLethal(player, ctx)
			if protection then
				humanoid.Health = 1
				trainee.ProtectedUntil = trainTime + protection
			else
				onDown(player, trainee, humanoid)
				soulRuntime:Reset(player) -- run'da bir kez olan pasifler burada yeniden denenebilir
				return
			end
		end
		soulRuntime:OnHurt(player, source, ctx)
	end,
	HealPlayer = heal,
	ShieldPlayer = function(player, amount, duration)
		local trainee = trainees[player]
		if trainee then
			setShield(player, trainee, math.max(amount, trainee.Shield))
			trainee.ShieldUntil = trainTime + duration
		end
	end,
	BuffPlayer = function(player, id, bonuses, duration)
		if trainees[player] then
			soulRuntime:Buff(player, id, bonuses, duration, trainTime)
		end
	end,
	DashPlayer = function(player, direction, distance, duration, height, steer, hold)
		local from = positions[player]
		if from == nil then
			return Vector3.zero
		end
		return PlayerDash.Move(player, from, direction, distance, duration, height or 0, steer or 0, hold or 0, confine)
	end,
	ProtectPlayer = function(player, duration)
		local trainee = trainees[player]
		if trainee then
			trainee.ProtectedUntil = math.max(trainee.ProtectedUntil, trainTime + duration)
		end
	end,
	GetHealthRatio = function(player)
		local humanoid = humanoidOf(player)
		return if humanoid and humanoid.MaxHealth > 0 then humanoid.Health / humanoid.MaxHealth else 0
	end,
	GetSoulState = function(player)
		return soulRuntime:State(player)
	end,
	WeakenMob = function(mob, bonus, duration)
		MobStatus.Weaken(mob, bonus, duration, trainTime)
	end,
	BurnMob = function(mob, spec)
		mobStatus:Burn(mob, spec, trainTime)
	end,
	IsBurning = MobStatus.IsBurning,
	-- Alanda düşen takım arkadaşı olmaz: dirilten ulti tek kişilik run'daki gibi davranır.
	ReviveTeammate = function()
		return "Solo" :: "Solo"
	end,
	-- Alanda karşılığı olmayanlar: kukla itilmez, yavaşlamaz, donmaz.
	PushMob = nothing,
	SlowMob = nothing,
	FreezeMob = nothing,
	-- Alanda asker yoktur.
	PauseSpawns = function() end,
	SummonAlly = function()
		return false
	end,
	ConvertMob = function()
		return false
	end,
	CountAllies = function()
		return 0
	end,
	WasBossKilled = function()
		return false
	end,
	DrainHealth = function(player, ratio)
		local humanoid = humanoidOf(player)
		if humanoid then
			humanoid.Health = math.max(humanoid.Health - humanoid.MaxHealth * ratio, 1)
		end
	end,
	GetRunLevel = function()
		return 1
	end,
	StunPlayer = nothing,
	SpawnTelegraph = nothing,
	SpawnEnemyProjectile = nothing,
	CutEnemyProjectiles = nothing,
	DespawnMob = nothing,
	SpawnMob = function()
		return false
	end,
}

-- Yer tutucu alan ve kukla (sadece Init) -----------------------------------------------------
local function block(parent: Instance, name: string, size: Vector3, position: Vector3, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Position = position
	part.Anchored = true
	part.Material = Enum.Material.WoodPlanks
	part.Color = color
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local WOOD = Color3.fromRGB(110, 78, 52)
local DARK_WOOD = Color3.fromRGB(62, 42, 32)
local STRAW = Color3.fromRGB(214, 180, 112)
local LANTERN = Color3.fromRGB(255, 196, 120)

local function buildDummy(parent: Instance)
	local model = Instance.new("Model")
	model.Name = "Dummy"
	local base = dummyPosition
	local parts = {
		block(model, "Base", Vector3.new(4, 0.6, 4), base + Vector3.new(0, 0.3, 0), DARK_WOOD),
		block(model, "Post", Vector3.new(0.7, 6, 0.7), base + Vector3.new(0, 3.5, 0), DARK_WOOD),
		block(model, "Arms", Vector3.new(5, 0.6, 0.6), base + Vector3.new(0, 4.6, 0), DARK_WOOD),
		block(model, "Body", Vector3.new(2.4, 2.8, 1.8), base + Vector3.new(0, 3.8, 0), STRAW),
		block(model, "Head", Vector3.new(1.6, 1.6, 1.6), base + Vector3.new(0, 6.2, 0), STRAW),
	}
	for _, part in parts do
		-- Yer efektleri (istemci zemin ışını) kuklanın üstüne değil zemine çizilsin.
		part.CanQuery = false
		-- İçinden geçilir: iz bırakan silahlar (Ice Walker) kuklanın dibinden yürümeyi gerektirir.
		part.CanCollide = false
	end
	parts[4].Material = Enum.Material.Fabric
	parts[5].Material = Enum.Material.Fabric
	model.Parent = parent
end

local function buildArena(lobby: Instance)
	local size = SETTINGS.ArenaSize
	local model = Instance.new("Model")
	model.Name = "TrainingArena"
	-- Az parçalı ve küçük: istemcide hep yüklü kalsın, ışınlanan oyuncu zemini beklemesin.
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	block(model, "Floor", Vector3.new(size, 2, size), center - Vector3.new(0, 1, 0), WOOD)
	for _, side in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
		local along = if side.X ~= 0 then Vector3.new(1, 0, size) else Vector3.new(size, 0, 1)
		local edge = center + side * (half - 0.5)
		block(model, "Fence", along + Vector3.new(0, 3, 0), edge + Vector3.new(0, 1.5, 0), DARK_WOOD)
		-- Zıplayıp alandan düşmesin diye çitin üstünde görünmez duvar.
		local wall = block(model, "Wall", along + Vector3.new(0, 40, 0), edge + Vector3.new(0, 20, 0), DARK_WOOD)
		wall.Transparency = 1
		wall.CanQuery = false
	end
	-- Lobi gece: kuklanın çevresini dört fener aydınlatır.
	for _, corner in { Vector3.new(1, 0, 1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, -1) } do
		local spot = dummyPosition + corner * 26
		block(model, "LanternPost", Vector3.new(0.8, 9, 0.8), spot + Vector3.new(0, 4.5, 0), DARK_WOOD)
		local lantern = block(model, "Lantern", Vector3.new(2, 2.4, 2), spot + Vector3.new(0, 10, 0), LANTERN)
		lantern.Material = Enum.Material.Neon
		local light = Instance.new("PointLight")
		light.Color = LANTERN
		light.Range = 45
		light.Brightness = 0.9
		light.Parent = lantern
	end
	buildDummy(model)
	model.Parent = lobby
end

-- Kişi 3'ün modeli varsa alanın ortası modelin pivotu, kuklanın yeri içindeki "Dummy"dir.
local function setupArena()
	local lobby = workspace:FindFirstChild("Lobby")
	if lobby == nil then
		return false
	end
	local existing = lobby:FindFirstChild("TrainingArena")
	if existing and existing:IsA("Model") then
		existing.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		center = existing:GetPivot().Position
		dummyPosition = center + SETTINGS.DummyOffset
		local found = existing:FindFirstChild("Dummy", true)
		if found and found:IsA("PVInstance") then
			local p = found:GetPivot().Position
			dummyPosition = Vector3.new(p.X, center.Y, p.Z)
		else
			buildDummy(existing)
		end
	else
		buildArena(lobby)
	end
	dummy.Position = dummyPosition + Vector3.new(0, ROOT_HEIGHT, 0)
	grid:Rebuild({ dummy }, 1) -- kukla kıpırdamaz: ızgara bir kez kurulur
	return true
end

-- Oyuncular ------------------------------------------------------------------------------------
local function rootOf(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		return root, humanoid
	end
	return nil, nil
end

local function place(player: Player, target: CFrame)
	local character = player.Character
	if character == nil then
		return
	end
	readyAt[player] = os.clock() + SETTINGS.ReenterDelay
	SecurityService:AllowTeleport(player, target.Position)
	character:PivotTo(target)
	-- İstemci (RunController) zemin yüklenene kadar karakteri tutar ve gecikmede hedefe kendisi geçer.
	character:SetAttribute("SwarmArrive", nil)
	character:SetAttribute("SwarmArrive", target.Position)
end

local function sendToArena(player: Player)
	-- Aynı anda gelenler üst üste binmesin; kuklaya dönük.
	local jitter = Vector3.new(random:NextNumber(-6, 6), ROOT_HEIGHT, random:NextNumber(-2, 2))
	local spot = center + SETTINGS.SpawnOffset + jitter
	local target = Vector3.new(dummyPosition.X, spot.Y, dummyPosition.Z)
	place(player, if (target - spot).Magnitude > 1e-3 then CFrame.lookAt(spot, target) else CFrame.new(spot))
end

local function sendToLobby(player: Player)
	local zone = LobbyService:GetZonePosition(SETTINGS.ZoneId)
	if zone then
		place(player, CFrame.new(zone + SETTINGS.ReturnOffset + Vector3.new(0, ROOT_HEIGHT, 0)))
	end
end

local function resetStats(trainee: Trainee)
	for i = 1, BUCKETS do
		trainee.Buckets[i] = 0
	end
	trainee.FirstHit = nil
	trainee.Total, trainee.Best = 0, 0
	trainee.SentDps, trainee.SentTotal = -1, -1 -- sıfırlar bir sonraki güncellemede gitsin
end

-- Oyuncunun havadaki mermileri: silah değişince eskisinin hasarı yeni silahın DPS'ine karışmasın.
local function clearProjectiles(player: Player)
	for i = projectiles.ActiveCount, 1, -1 do
		local p = projectiles.Active[i]
		if p.Source.Owner == player then
			ProjectileReplicator.OnEnd(p.Id)
			projectiles:Release(p)
		end
	end
end

local function startingSelection(player: Player): Selection
	local data = DataService:GetData(player)
	local equipped = data and data.EquippedWeapon
	local id = if equipped and Config.Weapons[equipped] then equipped else Config.Swarm.DefaultWeapon
	local soulId = data and data.EquippedSoul
	local owned = soulId and data and data.Souls[soulId]
	if soulId and owned and Config.Souls[soulId] then
		return {
			WeaponId = id,
			Level = 1,
			SoulId = soulId,
			SoulTier = math.min(owned.Tier, #Config.Souls[soulId].Tiers),
		}
	end
	return { WeaponId = id, Level = 1, SoulId = nil, SoulTier = 1 }
end

local function sendState(player: Player, trainee: Trainee)
	trainee.SentDps, trainee.SentTotal = -1, -1 -- istemci sayaçları sıfırlar; güncel değer yeniden gitsin
	Remotes.TrainingState:FireClient(player, {
		Weapon = trainee.Weapon.Id,
		Level = trainee.Weapon.Level,
		Soul = trainee.SoulId,
		SoulTier = trainee.SoulTier,
		DummyHits = trainee.DummyHits,
		Dummy = dummyPosition,
	})
end

-- Soul'un beklemeleri sıfırlanır, kalkanı kalkar, oyuncunun canı dolar.
local function resetSoul(player: Player, trainee: Trainee)
	for _, slot in SOUL_SLOTS do
		trainee.Cooldowns[slot] = 0
		trainee.Requests[slot] = false
	end
	setShield(player, trainee, 0)
	soulRuntime:Reset(player)
	local humanoid = humanoidOf(player)
	if humanoid then
		humanoid.Health = humanoid.MaxHealth
	end
end

-- Denenen Soul'u kurar (nil = Soul'suz): Tier statları ve HUD nitelikleri (istemci: Util/SoulHud).
local function applySoul(player: Player, trainee: Trainee, soulId: string?, tier: number)
	trainee.SoulId, trainee.SoulTier = soulId, tier
	trainee.SoulSource = if soulId then { Owner = player, SourceId = soulId } else nil
	StatService:SetTrialSoul(player, if soulId then StatCalculator.SoulBonuses(soulId, tier) else {})
	resetSoul(player, trainee)
	for _, slot in SOUL_SLOTS do
		trainee.ShownCooldowns[slot] = 0
		player:SetAttribute(`Soul{slot}Cooldown`, 0)
	end
	player:SetAttribute("SoulAbility", soulId)
end

local function join(player: Player)
	local selection = selections[player] or startingSelection(player)
	selections[player] = selection
	local trainee: Trainee = {
		Weapon = WeaponBase.new(selection.WeaponId, player, selection.Level),
		OutsideSince = nil,
		Buckets = table.create(BUCKETS, 0),
		Bucket = 1,
		FirstHit = nil,
		Total = 0,
		Best = 0,
		SentDps = -1,
		SentTotal = -1,
		SoulId = nil,
		SoulTier = 1,
		SoulSource = nil,
		Cooldowns = { Skill = 0, Ultimate = 0 },
		ShownCooldowns = { Skill = 0, Ultimate = 0 },
		Requests = { Skill = false, Ultimate = false },
		DummyHits = false,
		NextHit = 0,
		ProtectedUntil = 0,
		Shield = 0,
		ShieldUntil = 0,
		WeaponSteal = { Start = 0, Healed = 0 },
		StatSteal = { Start = 0, Healed = 0 },
	}
	trainees[player] = trainee
	applySoul(player, trainee, selection.SoulId, selection.SoulTier)
	table.insert(traineeList, player)
	ProjectileReplicator.SetRecipients(traineeList)
	player:SetAttribute("InTraining", true)
	sendState(player, trainee)
end

local function leave(player: Player)
	local trainee = trainees[player]
	if trainee == nil then
		return
	end
	clearProjectiles(player)
	soulRuntime:Reset(player)
	ProjectileReplicator.Flush() -- "bitti" kayıtları giden oyuncuya da ulaşsın
	trainees[player] = nil
	positions[player] = nil
	facing[player] = nil
	local index = table.find(traineeList, player)
	if index then
		table.remove(traineeList, index)
	end
	if player.Parent == Players then
		StatService:SetTrialSoul(player, nil)
		resetSoul(player, trainee)
		player:SetAttribute("SoulAbility", nil)
		player:SetAttribute("SoulSkillCooldown", nil)
		player:SetAttribute("SoulUltimateCooldown", nil)
		player:SetAttribute("InTraining", nil)
		Remotes.TrainingState:FireClient(player, nil)
	end
end

local function inArena(position: Vector3): boolean
	return math.abs(position.X - center.X) <= half
		and math.abs(position.Z - center.Z) <= half
		and math.abs(position.Y - center.Y) <= ARENA_HEIGHT
end

local function checkPlayer(player: Player, zone: Vector3?, now: number)
	local root = rootOf(player)
	local trainee = trainees[player]
	if root == nil then
		insideZone[player] = nil
		leave(player)
		return
	end
	local position = root.Position
	if inArena(position) then
		insideZone[player] = nil
		if position.Y < center.Y - FALL_DEPTH then
			sendToArena(player)
		end
		if trainee then
			trainee.OutsideSince = nil
		elseif now >= (noJoinUntil[player] or 0) then
			join(player)
		end
		return
	end
	if trainee then
		local since = trainee.OutsideSince or now
		trainee.OutsideSince = since
		-- Gecikme sadece ışınlanmanın hemen ardından gerekir; sonra alandan çıkan (menüden) hemen ayrılır.
		if now >= (readyAt[player] or 0) or now - since >= LEAVE_DELAY then
			leave(player)
		end
	end
	if zone == nil then
		return
	end
	local dx, dz = position.X - zone.X, position.Z - zone.Z
	local inside = dx * dx + dz * dz <= Config.Lobby.ZoneRadius * Config.Lobby.ZoneRadius
	if inside and not insideZone[player] and now >= (readyAt[player] or 0) then
		insideZone[player] = true
		sendToArena(player)
	elseif not inside then
		insideZone[player] = nil
	end
end

-- Döngü ----------------------------------------------------------------------------------------
local function refreshPositions()
	for _, player in traineeList do
		local root, humanoid = rootOf(player)
		if root and humanoid and inArena(root.Position) then
			local p = root.Position
			-- Zıplarken mermiler ve efektler havaya kalkmasın: run'daki gibi yerde duran kökün yüksekliği.
			positions[player] = Vector3.new(p.X, center.Y + humanoid.HipHeight + root.Size.Y / 2, p.Z)
			local look = root.CFrame.LookVector
			local flat = Vector3.new(look.X, 0, look.Z)
			if flat.Magnitude > 1e-3 then
				facing[player] = flat.Unit
			end
		else
			positions[player] = nil
		end
	end
end

local function onProjectileHit(p: ProjectileSystem.Projectile, mob: Types.Mob)
	ctx.DealDamage(mob, p.Damage, p.Source)
	local onHit = p.OnHit
	if onHit then
		onHit(mob)
	end
end

local function onProjectileEarlyEnd(p: ProjectileSystem.Projectile)
	ProjectileReplicator.OnEnd(p.Id)
end

local function onProjectileBounce(p: ProjectileSystem.Projectile, oldId: number)
	ProjectileReplicator.OnEnd(oldId)
	ProjectileReplicator.OnSpawn(p.Id, p.VisualId, Vector3.new(p.X, p.Y, p.Z), p.DirX, p.DirZ, p.Speed, p.Remaining)
end

-- Her StatsInterval'de: DPS'i hesaplar, değiştiyse gönderir, sıradaki kovaya geçer.
local function publishStats(player: Player, trainee: Trainee)
	local sum = 0
	for i = 1, BUCKETS do
		sum += trainee.Buckets[i]
	end
	local first = trainee.FirstHit
	-- İlk sn'lerde pencere henüz dolmadı: geçen süreye bölünür (en az 1 sn, tek vuruş DPS'i şişirmesin).
	local elapsed = if first then math.clamp(trainTime - first, 1, SETTINGS.DpsWindow) else SETTINGS.DpsWindow
	local dps = math.round(sum / elapsed)
	local total = math.round(trainee.Total)
	if dps ~= trainee.SentDps or total ~= trainee.SentTotal then
		trainee.SentDps, trainee.SentTotal = dps, total
		Remotes.TrainingStats:FireClient(player, dps, total, math.round(trainee.Best))
	end
	trainee.Bucket = trainee.Bucket % BUCKETS + 1
	trainee.Buckets[trainee.Bucket] = 0
end

-- Q ya da ulti: bekleme ilerler, istek varsa ve hazırsa çalışır, HUD niteliği yazılır (kalan tam saniye).
local function tickSoulSlot(
	player: Player,
	trainee: Trainee,
	slot: SoulSlot,
	ability: Types.SoulAbility,
	activate: Behaviors.SoulAbilityFn,
	dt: number
)
	local remaining = math.max(trainee.Cooldowns[slot] - dt, 0)
	trainee.Cooldowns[slot] = remaining
	local recast = soulRuntime:CanRecast(player, slot, trainTime)
	if trainee.Requests[slot] then
		trainee.Requests[slot] = false
		if remaining <= 0 or recast then
			local done, notice =
				activate(player, ability, trainee.SoulTier, ctx, trainee.SoulSource :: Types.DamageSource)
			if done then
				SoulSound.Play(player, trainee.SoulId, if recast and slot == "Skill" then "Recast" else slot, ctx)
				if ability.SceneTime then
					ctx.ProtectPlayer(player, SoulRuntime.SceneProtection(ability.SceneTime))
					Remotes.SoulScene:FireClient(player, trainee.SoulId)
				end
				if not recast then
					trainee.Cooldowns[slot] = if ability.OncePerRun
						then SETTINGS.OncePerRunCooldown
						else ability.Cooldown
				end
				recast = soulRuntime:CanRecast(player, slot, trainTime)
			elseif notice then
				-- "Düşünce dirileceksin": alanda düşmek için kuklanın vurması gerekir.
				if notice == "UI.Notice.SelfRevive" and not trainee.DummyHits then
					notice = "UI.Notice.TrainingSelfRevive"
				end
				Remotes.Notice:FireClient(player, notice)
			end
		end
	end
	local shown = if recast then 0 else math.ceil(trainee.Cooldowns[slot])
	if trainee.ShownCooldowns[slot] ~= shown then
		trainee.ShownCooldowns[slot] = shown
		player:SetAttribute(`Soul{slot}Cooldown`, shown)
	end
end

local dummySource: Types.DamageSource = { Owner = nil, SourceId = SETTINGS.DummyMobId, Mob = dummy, MobUid = dummy.Uid }

local function tickSouls(dt: number)
	soulRuntime:StepBuffs(trainTime)
	mobStatus:Step(ctx)
	soulPassiveElapsed += dt
	local passiveStep = 0
	if soulPassiveElapsed >= SOUL_PASSIVE_STEP then
		passiveStep = soulPassiveElapsed
		soulPassiveElapsed = 0
	end
	for _, player in traineeList do
		local trainee = trainees[player]
		if trainee.Shield > 0 and trainTime >= trainee.ShieldUntil then
			setShield(player, trainee, 0)
		end
		local soulId = trainee.SoulId
		local config = soulId and Config.Souls[soulId]
		local definition = soulId and Content.Souls[soulId]
		if config and definition and positions[player] then
			soulRuntime:Tick(player, trainee.SoulTier, ctx, dt, passiveStep)
			if config.Skill and definition.Skill then
				tickSoulSlot(player, trainee, "Skill", config.Skill, definition.Skill, dt)
			end
			if config.Ultimate and definition.Ultimate then
				tickSoulSlot(player, trainee, "Ultimate", config.Ultimate, definition.Ultimate, dt)
			end
		end
		if passiveStep > 0 then
			heal(player, (getStats(player).HealthRegen or 0) * passiveStep) -- run'da StatService yeniler
		end
		if trainee.DummyHits and trainTime >= trainee.NextHit then
			trainee.NextHit = trainTime + SETTINGS.DummyHitInterval
			ctx.DamagePlayer(player, SETTINGS.DummyHitDamage, dummySource)
		end
	end
end

local function tick(dt: number)
	trainTime += dt
	refreshPositions()
	-- Run'daki sıra: önce uçan mermiler ilerler, sonra silahlar yeni mermi atar.
	projectiles:Step(dt, ctx.FindMobsInRadius, onProjectileHit, onProjectileEarlyEnd, onProjectileBounce)
	for _, player in traineeList do
		local trainee = trainees[player]
		if trainee and positions[player] then
			trainee.Weapon:Tick(dt, ctx)
		end
	end
	tickSouls(dt)
	ProjectileReplicator.Flush()
	DamageReplicator.Flush()
	statsAccumulator += dt
	if statsAccumulator >= SETTINGS.StatsInterval then
		statsAccumulator -= SETTINGS.StatsInterval
		for _, player in traineeList do
			publishStats(player, trainees[player])
		end
	end
end

local function onSimulation(frameDt: number)
	if ServerRole.Get() ~= "Lobby" then
		return
	end
	checkAccumulator += frameDt
	if checkAccumulator >= CHECK_INTERVAL then
		checkAccumulator = 0
		local zone = LobbyService:GetZonePosition(SETTINGS.ZoneId)
		local now = os.clock()
		for _, player in Players:GetPlayers() do
			checkPlayer(player, zone, now)
		end
	end
	if #traineeList == 0 then
		return -- alan boşken hiç iş yok
	end
	accumulator = math.min(accumulator + frameDt, STEP * MAX_STEPS_PER_FRAME)
	while accumulator >= STEP do
		accumulator -= STEP
		tick(STEP)
	end
end

-- Denenen silahı değiştirir. Oyuncu alanda değilse ya da silah / seviye geçersizse false.
function TrainingService.Select(
	_self: typeof(TrainingService),
	player: Player,
	weaponId: unknown,
	level: unknown
): boolean
	local trainee = trainees[player]
	local config = if type(weaponId) == "string" then Config.Weapons[weaponId] else nil
	if trainee == nil or config == nil then
		return false
	end
	if type(level) ~= "number" or level % 1 ~= 0 or level < 1 or level > config.MaxLevel then
		return false
	end
	clearProjectiles(player)
	local selection = selections[player]
	selection.WeaponId, selection.Level = config.Id, level
	trainee.Weapon = WeaponBase.new(config.Id, player, level)
	resetStats(trainee)
	sendState(player, trainee)
	return true
end

-- Denenen Soul'u değiştirir (soulId nil = Soul'suz). Sahip olmak gerekmez, kayda yazılmaz. Geçersizse false.
function TrainingService.SelectSoul(
	_self: typeof(TrainingService),
	player: Player,
	soulId: unknown,
	tier: unknown
): boolean
	local trainee = trainees[player]
	if trainee == nil then
		return false
	end
	local id: string? = nil
	local newTier = 1
	if soulId ~= nil then
		local config = if type(soulId) == "string" then Config.Souls[soulId] else nil
		if config == nil then
			return false
		end
		if type(tier) ~= "number" or tier % 1 ~= 0 or tier < 1 or tier > #config.Tiers then
			return false
		end
		id, newTier = config.Id, tier
	end
	local selection = selections[player]
	selection.SoulId, selection.SoulTier = id, newTier
	applySoul(player, trainee, id, newTier)
	resetStats(trainee)
	sendState(player, trainee)
	return true
end

-- Oyuncunun Q / ulti isteği (SoulService). Oyuncu alandaysa sıradaki tick'te çalışır ve true döner.
local function requestSoulCast(player: Player, slot: SoulSlot): boolean
	local trainee = trainees[player]
	if trainee == nil then
		return false
	end
	trainee.Requests[slot] = true
	return true
end

-- Kukla oyuncuya vursun mu. Oyuncu alanda değilse false.
function TrainingService.SetDummyHits(_self: typeof(TrainingService), player: Player, enabled: boolean): boolean
	local trainee = trainees[player]
	if trainee == nil then
		return false
	end
	trainee.DummyHits = enabled
	trainee.NextHit = trainTime + SETTINGS.DummyHitInterval
	sendState(player, trainee)
	return true
end

-- İstemci isteği. ID'ler ve seviye / Tier Config'e göre doğrulanır; istemciden başka sayı gelmez.
local function onRequest(player: Player, action: unknown, value: unknown, level: unknown)
	local trainee = trainees[player]
	if trainee == nil or ServerRole.Get() ~= "Lobby" then
		return
	end
	if action == "Weapon" then
		TrainingService:Select(player, value, level)
	elseif action == "Soul" then
		TrainingService:SelectSoul(player, value, level)
	elseif action == "DummyHits" and type(value) == "boolean" then
		TrainingService:SetDummyHits(player, value)
	elseif action == "Reset" then
		resetStats(trainee)
		resetSoul(player, trainee)
	elseif action == "Exit" then
		noJoinUntil[player] = os.clock() + SETTINGS.ReenterDelay
		leave(player)
		sendToLobby(player)
	end
end

-- Test ve hata ayıklama için: oyuncunun denemesi (yoksa nil).
function TrainingService.GetState(_self: typeof(TrainingService), player: Player): { [string]: any }?
	local trainee = trainees[player]
	if trainee == nil then
		return nil
	end
	return {
		Weapon = trainee.Weapon.Id,
		Level = trainee.Weapon.Level,
		Dps = trainee.SentDps,
		Total = trainee.Total,
		Best = trainee.Best,
		Projectiles = projectiles.ActiveCount,
		Soul = trainee.SoulId,
		SoulTier = trainee.SoulTier,
		SkillCooldown = trainee.Cooldowns.Skill,
		UltimateCooldown = trainee.Cooldowns.Ultimate,
		Shield = trainee.Shield,
		DummyHits = trainee.DummyHits,
	}
end

function TrainingService:Init()
	SoulService:SetTrainingCast(requestSoulCast)
end

function TrainingService:Start()
	-- Korumalı bağlama her sunucuda: run sunucusunda gelen istek "beklenmeyen remote" sayılmasın.
	SecurityService:Guard(Remotes.TrainingRequest, "TrainingRequest", onRequest)
	if not SETTINGS.Enabled or ServerRole.Get() ~= "Lobby" or not setupArena() then
		return
	end
	RunService.PostSimulation:Connect(onSimulation)
	Players.PlayerRemoving:Connect(function(player)
		leave(player)
		selections[player] = nil
		insideZone[player] = nil
		readyAt[player] = nil
		noJoinUntil[player] = nil
	end)
	-- Studio benzetimi: lobi run'a dönüşünce denemeler biter, mermi görselleri yine herkese gider.
	ServerRole.Changed:Connect(function(role)
		if role == "Run" then
			for _, player in table.clone(traineeList) do
				leave(player)
			end
			ProjectileReplicator.SetRecipients(nil)
		end
	end)
end

return TrainingService
