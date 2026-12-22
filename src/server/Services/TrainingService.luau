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
local Types = require(ReplicatedStorage.Shared.Types)
local PlayerAttack = require(ServerScriptService.Server.Core.PlayerAttack)
local ServerRole = require(ServerScriptService.Server.Core.ServerRole)
local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)
local DamageReplicator = require(ServerScriptService.Server.Net.DamageReplicator)
local ProjectileReplicator = require(ServerScriptService.Server.Net.ProjectileReplicator)
local ProjectileSystem = require(ServerScriptService.Server.Swarm.ProjectileSystem)
local SpatialGrid = require(ServerScriptService.Server.Swarm.SpatialGrid)
local DataService = require(ServerScriptService.Server.Services.DataService)
local LobbyService = require(ServerScriptService.Server.Services.LobbyService)
local SecurityService = require(ServerScriptService.Server.Services.SecurityService)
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

type Selection = { WeaponId: string, Level: number }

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

local ctx: Types.Context = {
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
		local damage, crit = PlayerAttack.Roll(math.max(baseDamage, 0), getStats(owner), mob.TypeId, random)
		DamageReplicator.OnHit(owner, mob, damage, crit)
		trainee.FirstHit = trainee.FirstHit or trainTime
		trainee.Buckets[trainee.Bucket] += damage
		trainee.Total += damage
		trainee.Best = math.max(trainee.Best, damage)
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
				spec.Radius,
				spec.Spin or 0
			)
		else
			ProjectileReplicator.OnEffect(spec.EffectId, spec.Position, spec.Radius)
		end
	end,
	PlaySound = function(owner, name)
		ProjectileReplicator.OnSound(name, owner.UserId)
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
	-- Alanda karşılığı olmayanlar: kukla itilmez, yavaşlamaz, vurmaz; can azalmadığı için iyileşme de yok.
	PushMob = nothing,
	SlowMob = nothing,
	DamagePlayer = nothing,
	StunPlayer = nothing,
	SpawnTelegraph = nothing,
	SpawnEnemyProjectile = nothing,
	DespawnMob = nothing,
	HealPlayer = function()
		return 0
	end,
	ShieldPlayer = nothing,
	ReviveTeammate = function()
		return "Solo" :: "Solo"
	end,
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
	return { WeaponId = id, Level = 1 }
end

local function sendState(player: Player, selection: Selection)
	Remotes.TrainingState:FireClient(player, {
		Weapon = selection.WeaponId,
		Level = selection.Level,
		Dummy = dummyPosition,
	})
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
	}
	trainees[player] = trainee
	table.insert(traineeList, player)
	ProjectileReplicator.SetRecipients(traineeList)
	player:SetAttribute("InTraining", true)
	sendState(player, selection)
end

local function leave(player: Player)
	if trainees[player] == nil then
		return
	end
	clearProjectiles(player)
	ProjectileReplicator.Flush() -- "bitti" kayıtları giden oyuncuya da ulaşsın
	trainees[player] = nil
	positions[player] = nil
	facing[player] = nil
	local index = table.find(traineeList, player)
	if index then
		table.remove(traineeList, index)
	end
	if player.Parent == Players then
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
	local selection = { WeaponId = config.Id, Level = level }
	selections[player] = selection
	trainee.Weapon = WeaponBase.new(config.Id, player, level)
	resetStats(trainee)
	sendState(player, selection)
	return true
end

-- İstemci isteği. Silah ID'si ve seviye Config'e göre doğrulanır; istemciden sayı olarak sadece seviye gelir.
local function onRequest(player: Player, action: unknown, weaponId: unknown, level: unknown)
	local trainee = trainees[player]
	if trainee == nil or ServerRole.Get() ~= "Lobby" then
		return
	end
	if action == "Weapon" then
		TrainingService:Select(player, weaponId, level)
	elseif action == "Reset" then
		resetStats(trainee)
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
	}
end

function TrainingService:Init() end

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
