--!strict
-- Mermi ve alan efekti görselleri. Sadece görsel: hasarı sunucu hesaplar, istemci hiçbir şey göndermez.
--
--   * Mermi: sunucu doğum anını, yönü, hızı ve menzili bir kez gönderir; istemci düz çizgide
--     kendisi ilerletir. Delme hakkı dolup erken biten mermi için sunucu "bitti" gönderir.
--   * Efekt: yer tutucu, yerde genişleyip solan bir disk.
--   * Tüm modeller Init'te havuza alınır; oyun sırasında Instance yaratılmaz.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local ProjectileProtocol = require(ReplicatedStorage.Shared.Net.ProjectileProtocol)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local ModelTemplate = require(script.Parent.Parent.Util.ModelTemplate)
local Sfx = require(script.Parent.Parent.Util.Sfx)
local TelegraphRenderer = require(script.Parent.Parent.Util.TelegraphRenderer)
local MobRenderer = require(script.Parent.MobRenderer)

type Pool = {
	Free: { BasePart },
	FreeCount: number,
	Offset: CFrame, -- pivot -> Root
	Placeholder: boolean,
}

type Shot = {
	Id: number,
	Index: number,
	Root: BasePart,
	Pool: Pool,
	X: number,
	Y: number,
	Z: number,
	DirX: number,
	DirZ: number,
	Speed: number,
	Range: number,
	Start: number,
	Rotation: CFrame,
}

type Effect = {
	Index: number,
	Root: BasePart,
	Pool: Pool,
	Position: Vector3,
	Radius: number,
	Start: number,
	-- Oyuncuya bağlı efekt: her karede Anchor'un konumu + (OffsetX, OffsetZ) yerine çizilir.
	Anchor: BasePart?,
	OffsetX: number,
	OffsetZ: number,
	Spin: number, -- rad/sn; bağlı efekt sahibinin etrafında döner
}

-- Görsel sabitler (denge değil).
local PARK = CFrame.new(0, 5100, 0)
local ROOT_HEIGHT = 3 -- sunucudaki Y oyuncu kök parçası yüksekliği; zemin bulunamazsa efekt diski bu kadar iner
local GROUND_RAY_UP = 2 -- zemin ışını efekt noktasının bu kadar üstünden başlar (stud)
local GROUND_RAY_DOWN = 12
local GROUND_LIFT = 0.1 -- efekt diski zeminin bu kadar üstünde çizilir
local EFFECT_DURATION = 0.35
local EFFECT_POOL_SIZE = 12
-- Aynı anda çok kopyası ekranda duran efektler için daha büyük havuz. PetalBlade: yaprak başına ~2-3 kopya
-- (0.15 sn'de bir yeniden çizilir, 0.35 sn yaşar); 12 yapraklı Blossom + Multishot ~36 kopya ister.
local EFFECT_POOL_SIZES: { [string]: number } = {
	PetalBlade = 48,
	BlackFlame = 32,
	DemonFire = 24,
	PoisonMark = 32,
	FireBloom = 32,
	FlameDash = 24,
	FlameCharge = 24,
	BurningStep = 48,
	GodspeedSpark = 24,
	MagicBeam = 24,
	ShadowAura = 48,
}
-- Aynı anda az uçan iri mermiler: MaxProjectiles kadar kopya gerekmez.
local SHOT_POOL_SIZES: { [string]: number } = {
	GiantArrow = 8,
	SpiralShuriken = 8,
	RedOrb = 8,
	-- The Demon of the Crescent Moon hilalleri çok parçalı (Crescent Barrage tek atışta 2 x 16 hilal).
	CrescentGreatSlash = 8,
	CrescentSlash = 24,
	CrescentBarrage = 64,
}
local DEFAULT_POOL_SIZE = 40 -- Visuals listesinde olmayan ad için
local FLAT = CFrame.Angles(0, 0, math.pi / 2) -- silindiri yere yatır

local MAX_SHOTS = Config.Swarm.MaxProjectiles

-- Yer efektleri gerçek zemine konur: karakter boyu (kök yüksekliği) değişince disk zeminin altında
-- kalmasın. Havuz parçaları ve mob modelleri CanQuery kapalı; karakterler filtrede.
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.RespectCanCollide = true
groundParams.IgnoreWater = true

local function refreshGroundFilter()
	local list: { Instance } = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(list, player.Character)
		end
	end
	groundParams.FilterDescendantsInstances = list
end

local function effectGroundY(x: number, y: number, z: number): number
	local hit = workspace:Raycast(
		Vector3.new(x, y + GROUND_RAY_UP, z),
		Vector3.new(0, -(GROUND_RAY_UP + GROUND_RAY_DOWN), 0),
		groundParams
	)
	return if hit then hit.Position.Y + GROUND_LIFT else y - ROOT_HEIGHT + GROUND_LIFT
end

local ProjectileRenderer = {
	Name = "ProjectileRenderer",
}

local shotPools: { [number]: Pool } = {} -- görsel numarası -> havuz (0 = varsayılan)
local effectPools: { [number]: Pool } = {}

local shots: { Shot } = {}
local shotCount = 0
local shotById: { [number]: Shot } = {}
local freeShots: { Shot } = {} -- boştaki kayıt tabloları (yeniden kullanılır)
local effects: { Effect } = {}
local effectCount = 0
local freeEffects: { Effect } = {}

local moveParts: { BasePart } = {}
local moveCFrames: { CFrame } = {}
local lastMoveCount = 0
local parkQueue: { BasePart } = {}
local parkCount = 0
local simTime = 0 -- duraklamada duran görsel saat
local paused = false
local stats = { Spawned = 0, Ended = 0, Effects = 0, Bytes = 0 }

-- Havuzlar (sadece Init) -------------------------------------------------------------------
-- Model yokken vuruş genişliğinden belirgin farklı olan mermilerin yer tutucu boyu (top olarak çizilir).
local PLACEHOLDER_BALLS: { [string]: number } = {
	BossFist = 4, -- Upper Moon yumruğu: çap = 2 x ProjectileRadius (Config)
}

local PLACEHOLDER_BLOCKS: { [string]: Vector3 } = {
	GiantArrow = Vector3.new(8, 1, 12), -- genişlik (Config Width), kalınlık, boy
	SpiralShuriken = Vector3.new(10, 1, 10),
	RedOrb = Vector3.new(4, 4, 4),
}

-- Kendi modeli henüz yoksa başka bir modelin büyütülmüş kopyasıyla çizilen mermiler (Kişi 3 modeli gelince
-- Assets'teki model kullanılır). Crescent modeli ~10 stud genişliğinde.
local SCALED_FALLBACKS: { [string]: { Base: string, Scale: number } } = {
	CrescentGreatSlash = { Base = "Crescent", Scale = 3.8 }, -- 38 stud
	CrescentSlash = { Base = "Crescent", Scale = 1.9 }, -- 19 stud
	CrescentBarrage = { Base = "Crescent", Scale = 1.2 }, -- 12 stud
}

local function projectilePlaceholder(name: string): BasePart
	local part = Instance.new("Part")
	part.Name = "Root"
	local ball = PLACEHOLDER_BALLS[name]
	if ball then
		part.Shape = Enum.PartType.Ball
		part.Size = Vector3.new(ball, ball, ball)
	else
		part.Size = PLACEHOLDER_BLOCKS[name] or Vector3.new(0.3, 0.3, 1.8)
	end
	part.Material = Enum.Material.Neon
	part.Color = ModelTemplate.PlaceholderColor(name)
	part.Anchored = true
	ModelTemplate.QuietPart(part)
	return part
end

local function effectPlaceholder(name: string): BasePart
	local part = Instance.new("Part")
	part.Name = "Root"
	part.Shape = Enum.PartType.Cylinder
	part.Size = Vector3.new(0.2, 2, 2)
	part.Material = Enum.Material.Neon
	part.Color = ModelTemplate.PlaceholderColor(name)
	part.Transparency = 0.3
	part.Anchored = true
	ModelTemplate.QuietPart(part)
	return part
end

-- Görseli inmemiş Beam düz renkli bir şerit olarak çizilir: mermi modellerindeki Beam'ler kapalı başlar,
-- görselleri inince açılır (inmezse kapalı kalır, merminin geri kalanı yeter).
local waitingBeams: { [string]: { Beam } } = {} -- görsel -> onu bekleyen Beam'ler

local function holdBeams(copy: Instance)
	for _, item in copy:GetDescendants() do
		if item:IsA("Beam") then
			item.Enabled = false
			local list = waitingBeams[item.Texture]
			if list == nil then
				list = {}
				waitingBeams[item.Texture] = list
			end
			table.insert(list, item)
		end
	end
end

local function loadBeams()
	local textures = {}
	for texture in waitingBeams do
		table.insert(textures, texture)
	end
	if #textures == 0 then
		return
	end
	ContentProvider:PreloadAsync(textures, function(texture: string, status: Enum.AssetFetchStatus)
		local list = waitingBeams[texture]
		if list == nil then
			return
		end
		waitingBeams[texture] = nil
		if status ~= Enum.AssetFetchStatus.Success then
			warn(`[ProjectileRenderer] {texture} yüklenemedi ({status.Name}), mermi izi onsuz çizilir`)
			return
		end
		for _, beam in list do
			beam.Enabled = true
		end
	end)
end

local function buildPool(
	folder: Folder,
	category: string,
	name: string,
	size: number,
	makePlaceholder: (string) -> BasePart
): Pool
	local model, _, offset = ModelTemplate.FromAssets(category, name, "ProjectileRenderer")
	local fallback = SCALED_FALLBACKS[name]
	if model == nil and fallback and category == "Projectiles" then
		local base, baseRoot = ModelTemplate.FromAssets(category, fallback.Base, "ProjectileRenderer")
		if base and base:IsA("Model") and baseRoot then
			base:ScaleTo(base:GetScale() * fallback.Scale)
			model, offset = base, base:GetPivot():ToObjectSpace(baseRoot.CFrame)
		end
	end
	local template: Instance = model or makePlaceholder(name)
	local pool: Pool = { Free = {}, FreeCount = 0, Offset = offset, Placeholder = model == nil }
	local sub = Instance.new("Folder")
	sub.Name = `{category}_{name}`
	local hasBeams = template:FindFirstChildWhichIsA("Beam", true) ~= nil
	for i = 1, size do
		local copy, root = ModelTemplate.CloneWithRoot(template)
		copy.Name = `{name}_{i}`
		if hasBeams then
			holdBeams(copy)
		end
		if copy:IsA("Model") then
			copy:PivotTo(PARK)
		else
			root.CFrame = PARK
		end
		copy.Parent = sub
		pool.FreeCount += 1
		pool.Free[pool.FreeCount] = root
	end
	sub.Parent = folder
	return pool
end

local function take(pool: Pool): BasePart?
	if pool.FreeCount == 0 then
		return nil
	end
	local root = pool.Free[pool.FreeCount]
	pool.Free[pool.FreeCount] = nil
	pool.FreeCount -= 1
	return root
end

local function giveBack(pool: Pool, root: BasePart)
	pool.FreeCount += 1
	pool.Free[pool.FreeCount] = root
	parkCount += 1
	parkQueue[parkCount] = root
end

-- Mermiler ---------------------------------------------------------------------------------
local function releaseShot(shot: Shot)
	local last = shots[shotCount]
	shots[shot.Index] = last
	last.Index = shot.Index
	shots[shotCount] = nil
	shotCount -= 1
	if shotById[shot.Id] == shot then
		shotById[shot.Id] = nil
	end
	giveBack(shot.Pool, shot.Root)
	table.insert(freeShots, shot)
end

local function spawnEffect(
	effect: number,
	x: number,
	y: number,
	z: number,
	radius: number,
	anchor: BasePart?,
	offsetX: number,
	offsetZ: number,
	spin: number
)
	stats.Effects += 1
	local pool = effectPools[effect] or effectPools[0]
	local root = take(pool)
	if root == nil then
		return
	end
	local e = table.remove(freeEffects)
	if e == nil then
		e = {
			Index = 0,
			Root = root,
			Pool = pool,
			Position = Vector3.zero,
			Radius = 0,
			Start = 0,
			Anchor = nil,
			OffsetX = 0,
			OffsetZ = 0,
			Spin = 0,
		}
	end
	effectCount += 1
	local rec = e :: Effect
	rec.Index, rec.Root, rec.Pool = effectCount, root, pool
	rec.Position = Vector3.new(x, effectGroundY(x, y, z), z)
	rec.Radius, rec.Start = radius, simTime
	rec.Anchor, rec.OffsetX, rec.OffsetZ, rec.Spin = anchor, offsetX, offsetZ, spin
	effects[effectCount] = rec
end

local CANNON_BALL = table.find(Config.Visuals.Projectiles, "CannonBall")

local handlers: ProjectileProtocol.Handlers = {
	Spawn = function(id, visual, x, y, z, dirX, dirZ, speed, range)
		stats.Spawned += 1
		if visual == CANNON_BALL then
			MobRenderer:OnEnemyShot(x, z) -- topu atan mobun Attack animasyonu
		end
		local pool = shotPools[visual] or shotPools[0]
		local root = take(pool)
		if root == nil then
			return -- havuz dolu: bu mermi çizilmez
		end
		local previous = shotById[id]
		if previous then
			releaseShot(previous)
		end
		local shot = table.remove(freeShots)
		if shot == nil then
			shot = {
				Id = 0,
				Index = 0,
				Root = root,
				Pool = pool,
				X = 0,
				Y = 0,
				Z = 0,
				DirX = 1,
				DirZ = 0,
				Speed = 0,
				Range = 0,
				Start = 0,
				Rotation = CFrame.identity,
			}
		end
		local s = shot :: Shot
		shotCount += 1
		s.Id, s.Index, s.Root, s.Pool = id, shotCount, root, pool
		s.X, s.Y, s.Z, s.DirX, s.DirZ = x, y, z, dirX, dirZ
		s.Speed, s.Range, s.Start = speed, range, simTime
		s.Rotation = CFrame.lookAlong(Vector3.zero, Vector3.new(dirX, 0, dirZ)) * pool.Offset
		shots[shotCount] = s
		shotById[id] = s
	end,
	End = function(id)
		local shot = shotById[id]
		if shot then
			stats.Ended += 1
			releaseShot(shot)
		end
	end,
	Effect = function(effect, x, y, z, radius)
		spawnEffect(effect, x, y, z, radius, nil, 0, 0, 0)
	end,
	AttachedEffect = function(effect, userId, dx, dy, dz, radius, spin)
		-- Sahibinin karakteri bu istemcide yoksa (yüklenmedi, çıktı) efekt bağsız çizilemez; atlanır.
		local owner = Players:GetPlayerByUserId(userId)
		local character = owner and owner.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root == nil or not root:IsA("BasePart") then
			return
		end
		local p = root.Position
		spawnEffect(effect, p.X + dx, p.Y + dy, p.Z + dz, radius, root, dx, dz, spin)
	end,
	Telegraph = function(shape, x, y, z, dirX, dirZ, length, width, duration)
		TelegraphRenderer.Spawn(simTime, shape, x, y, z, dirX, dirZ, length, width, duration)
	end,
	Sound = function(sound, userId)
		local name = ProjectileProtocol.SoundName(sound)
		if name then
			Sfx.PlayWeapon(name, userId == Players.LocalPlayer.UserId)
		end
	end,
}

local function releaseEffect(e: Effect)
	local last = effects[effectCount]
	effects[e.Index] = last
	last.Index = e.Index
	effects[effectCount] = nil
	effectCount -= 1
	if e.Pool.Placeholder then
		e.Root.Transparency = 0.3
	end
	e.Anchor = nil
	giveBack(e.Pool, e.Root)
	table.insert(freeEffects, e)
end

-- Kare döngüsü --------------------------------------------------------------------------
local function render(frameDt: number)
	-- Seviye atlama duraklamasında sunucu mermileri de durur; görsel saat de durur.
	if not paused then
		simTime += frameDt
	end
	local now = simTime
	local n = 0

	local i = shotCount
	while i >= 1 do
		local shot = shots[i]
		i -= 1
		local distance = shot.Speed * (now - shot.Start)
		if distance >= shot.Range then
			releaseShot(shot)
		else
			n += 1
			moveParts[n] = shot.Root
			moveCFrames[n] = shot.Rotation
				+ Vector3.new(shot.X + shot.DirX * distance, shot.Y, shot.Z + shot.DirZ * distance)
		end
	end

	i = effectCount
	while i >= 1 do
		local e = effects[i]
		i -= 1
		local alpha = (now - e.Start) / EFFECT_DURATION
		if alpha >= 1 then
			releaseEffect(e)
		else
			if e.Pool.Placeholder then
				-- Sadece aktif birkaç efektte özellik yazılır (her mobda değil).
				local diameter = e.Radius * 2 * (0.3 + 0.7 * alpha)
				e.Root.Size = Vector3.new(0.2, diameter, diameter)
				e.Root.Transparency = 0.3 + 0.7 * alpha
			end
			n += 1
			moveParts[n] = e.Root
			local anchor = e.Anchor
			if anchor and anchor.Parent then
				-- Yükseklik doğuşta bulunan zeminde kalır; yatayda sahibini takip eder.
				local a = anchor.Position
				local ox, oz = e.OffsetX, e.OffsetZ
				if e.Spin ~= 0 then
					local turn = e.Spin * (now - e.Start)
					local cosT, sinT = math.cos(turn), math.sin(turn)
					ox, oz = ox * cosT - oz * sinT, ox * sinT + oz * cosT
				end
				e.Position = Vector3.new(a.X + ox, e.Position.Y, a.Z + oz)
			end
			moveCFrames[n] = CFrame.new(e.Position) * FLAT * e.Pool.Offset
		end
	end

	TelegraphRenderer.Render(now)

	for k = 1, parkCount do
		n += 1
		moveParts[n] = parkQueue[k]
		moveCFrames[n] = PARK
		parkQueue[k] = nil
	end
	parkCount = 0

	for k = n + 1, lastMoveCount do
		moveParts[k] = nil
		moveCFrames[k] = nil
	end
	lastMoveCount = n
	if n > 0 then
		workspace:BulkMoveTo(moveParts, moveCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- Herkese açık API -------------------------------------------------------------------------

-- Son çağrıdan beri alınan kayıtlar ve şu an çizilenler; çağrı sayaçları sıfırlar.
function ProjectileRenderer.TakeStats(_self: typeof(ProjectileRenderer))
	local copy = table.clone(stats)
	stats.Spawned, stats.Ended, stats.Effects, stats.Bytes = 0, 0, 0, 0
	return { Spawned = copy.Spawned, Ended = copy.Ended, Effects = copy.Effects, Bytes = copy.Bytes, Flying = shotCount }
end

function ProjectileRenderer:Init()
	local folder = Instance.new("Folder")
	folder.Name = "ProjectileModels"
	shotPools[0] = buildPool(folder, "Projectiles", "Default", DEFAULT_POOL_SIZE, projectilePlaceholder)
	for index, name in Config.Visuals.Projectiles do
		local size = SHOT_POOL_SIZES[name] or MAX_SHOTS
		shotPools[index] = buildPool(folder, "Projectiles", name, size, projectilePlaceholder)
	end
	effectPools[0] = buildPool(folder, "Effects", "Default", EFFECT_POOL_SIZE, effectPlaceholder)
	for index, name in Config.Visuals.Effects do
		local size = EFFECT_POOL_SIZES[name] or EFFECT_POOL_SIZE
		effectPools[index] = buildPool(folder, "Effects", name, size, effectPlaceholder)
	end
	folder.Parent = workspace
	task.spawn(loadBeams)
	TelegraphRenderer.Init(folder)

	local function watch(player: Player)
		player.CharacterAdded:Connect(refreshGroundFilter)
		player.CharacterRemoving:Connect(function()
			task.defer(refreshGroundFilter)
		end)
	end
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function()
		task.defer(refreshGroundFilter)
	end)
	refreshGroundFilter()

	Remotes.ProjectileEvents.OnClientEvent:Connect(function(packet: buffer)
		if typeof(packet) ~= "buffer" then
			return
		end
		stats.Bytes += buffer.len(packet)
		ProjectileProtocol.Decode(packet, handlers)
	end)
end

function ProjectileRenderer:Start()
	local runState = ReplicatedStorage:WaitForChild("RunState")
	paused = runState:GetAttribute("Paused") == true
	runState:GetAttributeChangedSignal("Paused"):Connect(function()
		paused = runState:GetAttribute("Paused") == true
	end)
	RunService.PreRender:Connect(function(dt)
		debug.profilebegin("Swarm.ProjectileRenderer")
		render(dt)
		debug.profileend()
	end)
end

return ProjectileRenderer
