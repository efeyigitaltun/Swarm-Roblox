--!strict
-- Mob modellerini havuzdan çizer. Sadece görsel: oyun mantığı yok, sunucuya bir şey göndermez.
--
--   * Model havuzu: sadece run haritasının dalga tablosundaki tipler için, harita belli olunca
--     MaxRenderedMobs kadar model (boss için BOSS_COPIES) birkaç kareye bölünerek bir kez klonlanır;
--     Endless Night başlarken Endless dalgalarındaki eksik tipler eklenir. Lobide model kurulmaz.
--     Çizim sırasında Instance yaratılmaz/silinmez; boştaki modeller PARK konumunda bekler.
--   * En yakınlar önce: RenderRefreshInterval'da bir, oyuncuya en yakın MaxRenderedMobs mob seçilir.
--   * İnterpolasyon: sunucu 15 Hz gönderir; her mob son iki konumu arasında bir tick gecikmeyle
--     yumuşakça kaydırılır.
--   * Animasyon sadece AnimationDistance içindeki moblarda; kemik animasyonu ayrıca en yakın
--     MaxAnimatedMobs mobla sınırlı (deri kaplı mesh + Animator mob başına pahalı, özellikle mobilde).
--
-- Model sözleşmesi (Kişi 3): ReplicatedStorage.Assets.Mobs.<ModelName>, kök parça adı "Root",
-- pivot ayak hizasında. Model yoksa tip için basit bir yer tutucu top kullanılır.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Maps = require(ReplicatedStorage.Shared.Progression.Maps)
local ModelTemplate = require(script.Parent.Parent.Util.ModelTemplate)
local MobSyncController = require(script.Parent.MobSyncController)

type ClientMob = MobSyncController.ClientMob

type TypePool = {
	Free: { BasePart },
	FreeCount: number,
	Offset: CFrame, -- pivot (ayak) -> Root
	BobHeight: number,
	BobSpeed: number,
	Wobble: number, -- yürürken sağa sola yatma (radyan)
	-- Kemik animasyonlu modeller (Animations klasöründe Walk/Attack). Animsiz tiplerde nil.
	Rigs: { [BasePart]: Rig }?,
	AttackRangeSq: number, -- yerel oyuncu bu kadar yakınsa (XZ, stud²) Attack oynar
	AttackRepeat: boolean, -- true: temas sürdükçe tekrar; false: mob başına bir kez (ör. patlayan)
	AttackSpeed: number, -- Attack hızı; vuruş anı sunucudaki fitil süresine (Params.FuseTime) denk gelsin diye
	WalkSpeed: number, -- Walk hızı: MoveSpeed / modelin WalkMoveSpeed niteliği (adımlar kaymasın)
}

-- Havuzdaki tek bir modelin animasyon izleri. Animator ilk kullanımda yüklenir (Init'te değil:
-- model o sırada henüz workspace'te değil).
type Rig = {
	Animator: Animator,
	WalkAnim: Animation?,
	AttackAnim: Animation?,
	Walk: AnimationTrack?,
	Attack: AnimationTrack?,
	Loaded: boolean,
	Walking: boolean,
	NextAttack: number, -- os.clock(); math.huge = bu mob için bitti
}

type Visual = {
	Slot: number,
	Uid: number,
	Mob: ClientMob,
	Root: BasePart,
	Pool: TypePool,
	Index: number, -- rendered dizisindeki yeri
	Yaw: number,
	Phase: number,
	Animate: boolean, -- kemik animasyonu bütçesinde mi (refreshSelection'da en yakınlara verilir)
}

-- Görsel sabitler (denge değil).
local PARK = CFrame.new(0, 5000, 0)
local ROOT_HEIGHT = 3 -- sunucudaki mob Y'si oyuncu kök parçası yüksekliğinde; modeli yere indir
local TURN_SPEED = 12 -- yönelme yumuşatması (1/sn)
local BOB_HEIGHT = 0.35
local BOB_SPEED = 9
-- Model bu varsayılanları niteliklerle değiştirebilir (Kişi 3): BobHeight, BobSpeed, WobbleDeg.
-- Kemiksiz bacaklı moblar için ucuz "koşturma": hızlı, alçak zıplama ve hafif yatma.
-- Kemik animasyonu (Kişi 3): model AnimationController/Animator ve "Animations" klasöründe Walk
-- (döngü) ve isteğe bağlı Attack içerir. Nitelikler: AttackRange (stud), AttackRepeat (bool),
-- AttackImpactTime (sn, Attack animasyonunda vuruş/patlama anı). Config'te Params.TriggerRange varsa
-- menzil odur; Params.FuseTime ve AttackImpactTime varsa Attack patlama anı fitille eşleşecek hızda oynar.
-- Animasyonlar sadece AnimationDistance içindeki en yakın MaxAnimatedMobs mobda oynar; diğerlerinde durur.

local SETTINGS = Config.Swarm
local STEP = 1 / SETTINGS.TickRate
local MAX_RENDERED = math.min(SETTINGS.MaxRenderedMobs, SETTINGS.MaxMobs)
local MIN_RENDERED = math.min(SETTINGS.MinRenderedMobs, MAX_RENDERED)
local BOSS_COPIES = 2 -- boss tipi başına havuzdaki model
local COPIES_PER_FRAME = 30 -- havuz kurulurken karede klonlanan model
-- Kalite ayarı: anlık üst sınır. Havuz MAX_RENDERED kadar; FPS düşükse daha azı çizilir.
local renderCap = MAX_RENDERED
local qualityTimer, qualityFrames = 0, 0
local ANIM_DISTANCE_SQ = SETTINGS.AnimationDistance * SETTINGS.AnimationDistance
local MAX_ANIMATED = SETTINGS.MaxAnimatedMobs

local MobRenderer = {
	Name = "MobRenderer",
}

local pools: { [string]: TypePool } = {}
local topHeights: { [string]: number } = {} -- tip -> modelin tepesinin ayaktan yüksekliği (hasar sayıları için)
local visualsBySlot: { [number]: Visual } = {} -- şu an çizilen slotlar
local recordOf: { [number]: Visual } = {}
local rendered: { Visual } = {}
local renderedCount = 0

-- Her karede yeniden kullanılan diziler (sıcak döngüde tablo yaratmıyoruz).
local moveParts: { BasePart } = {}
local moveCFrames: { CFrame } = {}
local lastMoveCount = 0
local parkQueue: { BasePart } = {}
local parkCount = 0

local candidates: { ClientMob } = {}
local distanceOf: { [ClientMob]: number } = {}
local wanted: { [number]: boolean } = {}
local refreshTimer = 0

local function byDistance(a: ClientMob, b: ClientMob): boolean
	return distanceOf[a] < distanceOf[b]
end

-- Model hazırlama (sadece Init) ----------------------------------------------------------
-- Bir mob tipi için şablon: (model, pivot->Root ofseti). Model yoksa yer tutucu top.
local function buildTemplate(typeId: string): (Instance, CFrame)
	local config = Config.Units[typeId]
	-- Boss modelleri assets/Bosses/<ModelName> altında.
	local assetFolder = if Config.Bosses[typeId] then "Bosses" else "Mobs"
	local model, _, offset = ModelTemplate.FromAssets(assetFolder, config.ModelName, "MobRenderer")
	if model then
		if model:IsA("Model") then
			local boxCFrame, boxSize = model:GetBoundingBox()
			topHeights[typeId] = boxCFrame.Y + boxSize.Y / 2 - model:GetPivot().Y
		elseif model:IsA("BasePart") then
			topHeights[typeId] = model.Size.Y
		end
		return model, offset
	end
	local radius = config.HitboxRadius
	topHeights[typeId] = radius * 2
	local part = Instance.new("Part")
	part.Name = "Root"
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.one * radius * 2
	part.Material = Enum.Material.SmoothPlastic
	part.Color = ModelTemplate.PlaceholderColor(typeId)
	part.Anchored = true
	ModelTemplate.QuietPart(part)
	return part, CFrame.new(0, radius, 0)
end

-- Kopyalar takılma olmasın diye birkaç kareye bölünerek klonlanır; havuz ilk kopyalardan itibaren kullanılır.
type BuildJob = { Pool: TypePool, Template: Instance, Folder: Folder, TypeId: string, Made: number, Copies: number }

local modelsFolder: Folder? = nil
local buildQueue: { BuildJob } = {}
local building = false
local warnedMissing: { [string]: boolean } = {}

local function addCopy(job: BuildJob)
	local pool = job.Pool
	job.Made += 1
	local copy, root = ModelTemplate.CloneWithRoot(job.Template)
	copy.Name = `{job.TypeId}_{job.Made}`
	if copy:IsA("Model") then
		copy:PivotTo(PARK)
	else
		root.CFrame = PARK
	end
	copy.Parent = job.Folder
	local rigs = pool.Rigs
	if rigs then
		local anims = copy:FindFirstChild("Animations")
		rigs[root] = {
			Animator = copy:FindFirstChildWhichIsA("Animator", true) :: Animator,
			WalkAnim = anims and anims:FindFirstChild("Walk") :: Animation?,
			AttackAnim = anims and anims:FindFirstChild("Attack") :: Animation?,
			Walk = nil,
			Attack = nil,
			Loaded = false,
			Walking = false,
			NextAttack = 0,
		}
	end
	pool.FreeCount += 1
	pool.Free[pool.FreeCount] = root
end

local function runBuildQueue()
	while #buildQueue > 0 do
		local made = 0
		while made < COPIES_PER_FRAME and #buildQueue > 0 do
			local job = buildQueue[1]
			addCopy(job)
			made += 1
			if job.Made >= job.Copies then
				table.remove(buildQueue, 1)
			end
		end
		task.wait()
	end
	building = false
end

-- Bir tip için havuzu kurar (zaten varsa bir şey yapmaz). Kopyalar sıradaki karelerde eklenir.
local function ensurePool(typeId: string)
	local folder = modelsFolder
	if pools[typeId] or folder == nil or Config.Units[typeId] == nil then
		return
	end
	local template, offset = buildTemplate(typeId)
	-- Aynı anda en fazla birkaç boss olur.
	local copies = if Config.Bosses[typeId] then BOSS_COPIES else MAX_RENDERED
	local bobHeight, bobSpeed, wobbleDeg = BOB_HEIGHT, BOB_SPEED, 0
	if template:IsA("Model") then
		bobHeight = tonumber(template:GetAttribute("BobHeight")) or bobHeight
		bobSpeed = tonumber(template:GetAttribute("BobSpeed")) or bobSpeed
		wobbleDeg = tonumber(template:GetAttribute("WobbleDeg")) or wobbleDeg
	end
	local attackRange, attackRepeat, attackSpeed, walkSpeed = 0, true, 1, 1
	local animated = false
	if template:IsA("Model") then
		attackRange = tonumber(template:GetAttribute("AttackRange")) or 0
		attackRepeat = template:GetAttribute("AttackRepeat") ~= false
		local params = (Config.Units[typeId] :: any).Params :: { [string]: number }?
		if params and params.TriggerRange then
			attackRange = params.TriggerRange
		end
		local impact = tonumber(template:GetAttribute("AttackImpactTime"))
		if params and params.FuseTime and params.FuseTime > 0 and impact then
			attackSpeed = impact / params.FuseTime
		end
		-- WalkMoveSpeed: Walk animasyonunun hazırlandığı yürüme hızı (stud/sn); mob daha hızlıysa Walk hızlanır.
		local walkRef = tonumber(template:GetAttribute("WalkMoveSpeed"))
		local moveSpeed = (Config.Units[typeId] :: any).MoveSpeed :: number?
		if walkRef and walkRef > 0 and moveSpeed and moveSpeed > 0 then
			walkSpeed = moveSpeed / walkRef
		end
		local anims = template:FindFirstChild("Animations")
		animated = anims ~= nil
			and anims:FindFirstChild("Walk") ~= nil
			and template:FindFirstChildWhichIsA("Animator", true) ~= nil
	end
	local pool: TypePool = {
		Free = {},
		FreeCount = 0,
		Offset = offset,
		BobHeight = bobHeight,
		BobSpeed = bobSpeed,
		Wobble = math.rad(wobbleDeg),
		Rigs = if animated then {} else nil,
		AttackRangeSq = attackRange * attackRange,
		AttackRepeat = attackRepeat,
		AttackSpeed = attackSpeed,
		WalkSpeed = walkSpeed,
	}
	pools[typeId] = pool
	local typeFolder = Instance.new("Folder")
	typeFolder.Name = typeId
	typeFolder.Parent = folder
	table.insert(
		buildQueue,
		{ Pool = pool, Template = template, Folder = typeFolder, TypeId = typeId, Made = 0, Copies = copies }
	)
	if not building then
		building = true
		task.spawn(runBuildQueue)
	end
end

-- Bir dalga tablosundaki bütün mob ve bossların havuzunu kurar (önce erken dalgalardakiler).
local function ensureWaveSet(waveSetId: string?)
	if waveSetId == nil then
		return
	end
	local waveSet = Config.Waves[waveSetId]
	if waveSet == nil then
		return
	end
	for _, wave in waveSet.Waves do
		for _, entry in wave.Mobs do
			ensurePool(entry.MobId)
		end
	end
	for _, boss in waveSet.Bosses or {} do
		ensurePool(boss.BossId)
	end
end

-- Run haritası belli olunca (sunucu ReplicatedStorage "Map" niteliğini yazar) o haritanın dalgaları;
-- Endless Night başlayınca ("EndlessWave") Endless dalgaları. Lobide ikisi de yok: hiç model kurulmaz.
local function syncPools()
	local mapId = ReplicatedStorage:GetAttribute("Map")
	if mapId == nil then
		return
	end
	local map = Maps.Resolve(mapId)
	ensureWaveSet(map.WaveSet)
	if ReplicatedStorage:GetAttribute("EndlessWave") ~= nil then
		ensureWaveSet(map.EndlessWaveSet or Config.EndlessNight.WaveSet)
	end
end

-- Dalga tablolarında olmayan bir tip geldi (Studio'da "spawn" komutu, bossun çağırdığı mob): bir kez uyar
-- ve havuzunu sonraki karede kur.
local function requestMissing(typeId: string)
	if warnedMissing[typeId] then
		return
	end
	warnedMissing[typeId] = true
	if Config.Units[typeId] == nil then
		return
	end
	if ReplicatedStorage:GetAttribute("Map") ~= nil then
		warn(`[MobRenderer] {typeId} haritanın dalga tablolarında yok; havuzu şimdi kuruluyor`)
	end
	task.defer(ensurePool, typeId)
end

-- Kemik animasyonu ------------------------------------------------------------------------
local function loadRig(rig: Rig)
	rig.Loaded = true
	local walk = rig.WalkAnim
	if walk then
		local track = rig.Animator:LoadAnimation(walk)
		track.Looped = true
		track.Priority = Enum.AnimationPriority.Movement
		rig.Walk = track
	end
	local attack = rig.AttackAnim
	if attack then
		local track = rig.Animator:LoadAnimation(attack)
		track.Looped = false
		track.Priority = Enum.AnimationPriority.Action
		rig.Attack = track
	end
end

local function stopRig(rig: Rig)
	local walk, attack = rig.Walk, rig.Attack
	if walk and walk.IsPlaying then
		walk:Stop(0)
	end
	if attack and attack.IsPlaying then
		attack:Stop(0)
	end
	rig.Walking = false
end

-- Yakındaki mob: Walk döner; yerel oyuncu AttackRange içindeyse Attack oynar.
local function animateRig(rig: Rig, pool: TypePool, distSq: number, now: number)
	if not rig.Loaded then
		loadRig(rig)
	end
	local walk = rig.Walk
	if walk and not rig.Walking then
		rig.Walking = true
		walk:Play(0.1, 1, pool.WalkSpeed)
	end
	local attack = rig.Attack
	if attack and distSq <= pool.AttackRangeSq and now >= rig.NextAttack then
		attack:Play(0.05, 1, pool.AttackSpeed)
		rig.NextAttack = if pool.AttackRepeat then now + math.max(attack.Length, 0.3) + 0.2 else math.huge
	end
end

-- Atama -------------------------------------------------------------------------------
local function release(visual: Visual)
	-- rendered dizisinden swap-remove
	local last = rendered[renderedCount]
	rendered[visual.Index] = last
	last.Index = visual.Index
	rendered[renderedCount] = nil
	renderedCount -= 1

	local pool = visual.Pool
	local rigs = pool.Rigs
	local rig = rigs and rigs[visual.Root]
	if rig and rig.Loaded then
		stopRig(rig)
	end
	pool.FreeCount += 1
	pool.Free[pool.FreeCount] = visual.Root
	parkCount += 1
	parkQueue[parkCount] = visual.Root
	visualsBySlot[visual.Slot] = nil
end

local function assign(mob: ClientMob)
	local pool = pools[mob.TypeId]
	if pool == nil then
		requestMissing(mob.TypeId)
		return
	end
	if pool.FreeCount == 0 or renderedCount >= renderCap then
		return
	end
	local root = pool.Free[pool.FreeCount]
	pool.Free[pool.FreeCount] = nil
	pool.FreeCount -= 1

	local delta = mob.Position - mob.PreviousPosition
	local yaw = if delta.Magnitude > 1e-3 then math.atan2(-delta.X, -delta.Z) else 0
	renderedCount += 1
	-- Kayıt tablosu slot başına bir kez yaratılır, sonra yeniden kullanılır.
	local visual = recordOf[mob.Slot]
	if visual == nil then
		visual = {
			Slot = mob.Slot,
			Uid = mob.Uid,
			Mob = mob,
			Root = root,
			Pool = pool,
			Index = renderedCount,
			Yaw = yaw,
			Phase = 0,
			Animate = false,
		}
		recordOf[mob.Slot] = visual
	end
	local v = visual :: Visual
	v.Uid = mob.Uid
	v.Mob = mob
	v.Root = root
	v.Pool = pool
	v.Index = renderedCount
	v.Yaw = yaw
	v.Phase = (mob.Uid * 0.618) % 1
	v.Animate = false
	local rigs = pool.Rigs
	local rig = rigs and rigs[root]
	if rig then
		rig.NextAttack = 0
	end
	visual = v
	rendered[renderedCount] = visual
	visualsBySlot[mob.Slot] = visual
end

local function isCurrent(visual: Visual): boolean
	local mob = visual.Mob
	return mob.Alive and mob.Uid == visual.Uid
end

local function focusPosition(): Vector3?
	local character = (Players.LocalPlayer :: Player).Character
	local root = character and character.PrimaryPart
	if root then
		return root.Position
	end
	local camera = workspace.CurrentCamera
	return camera and camera.Focus.Position
end

-- En yakın renderCap mobu seçer (bosslar her zaman), gerisini bırakır.
local function refreshSelection(focus: Vector3)
	local n = 0
	for _, mob in MobSyncController:GetMobs() do
		if mob.Alive then
			n += 1
			candidates[n] = mob
			local p = mob.Position
			local dx, dz = p.X - focus.X, p.Z - focus.Z
			-- Bosslar uzakta da her zaman çizilir (sıranın başına).
			distanceOf[mob] = if Config.Bosses[mob.TypeId] then -1 else dx * dx + dz * dz
		end
	end
	for i = n + 1, #candidates do
		candidates[i] = nil
	end
	-- Her zaman sıralı: kemik animasyonu bütçesi en yakınlara verilir (en fazla ~150 mob, saniyede 5 kez).
	table.sort(candidates, byDistance)

	table.clear(wanted)
	for i = 1, math.min(n, renderCap) do
		wanted[candidates[i].Slot] = true
	end
	local i = renderedCount
	while i >= 1 do
		local visual = rendered[i]
		if not isCurrent(visual) or not wanted[visual.Slot] then
			release(visual)
		end
		i -= 1
	end
	-- Kalite ayarı çizilen mob sınırını düşürdüyse animasyon bütçesi de aynı oranda düşer.
	local animBudget = math.floor(MAX_ANIMATED * renderCap / MAX_RENDERED)
	local animated = 0
	for k = 1, math.min(n, renderCap) do
		local mob = candidates[k]
		local visual = visualsBySlot[mob.Slot]
		if visual == nil then
			assign(mob)
			visual = visualsBySlot[mob.Slot]
		end
		if visual then
			local animate = visual.Pool.Rigs ~= nil and animated < animBudget and distanceOf[mob] < ANIM_DISTANCE_SQ
			if animate then
				animated += 1
			end
			visual.Animate = animate
		end
	end
end

-- Kare döngüsü --------------------------------------------------------------------------
-- FPS'i QualityCheckInterval'da bir ölçer, çizilen mob sınırını ayarlar.
local function updateQuality(frameDt: number)
	qualityTimer += frameDt
	qualityFrames += 1
	if qualityTimer < SETTINGS.QualityCheckInterval then
		return
	end
	local fps = qualityFrames / qualityTimer
	qualityTimer, qualityFrames = 0, 0
	if fps < SETTINGS.QualityLowFps and renderCap > MIN_RENDERED then
		renderCap = math.max(MIN_RENDERED, renderCap - SETTINGS.QualityStep)
	elseif fps > SETTINGS.QualityHighFps and renderCap < MAX_RENDERED then
		renderCap = math.min(MAX_RENDERED, renderCap + SETTINGS.QualityStep)
	end
end

local function render(frameDt: number)
	updateQuality(frameDt)
	local focus = focusPosition()
	refreshTimer += frameDt
	if focus and refreshTimer >= SETTINGS.RenderRefreshInterval then
		refreshTimer = 0
		refreshSelection(focus)
	end

	local now = os.clock()
	local turn = math.min(frameDt * TURN_SPEED, 1)
	local n = 0
	local i = renderedCount
	while i >= 1 do
		local visual = rendered[i]
		i -= 1
		if not isCurrent(visual) then
			release(visual)
			continue
		end
		local mob = visual.Mob
		local alpha = math.clamp((now - mob.UpdateTime) / STEP, 0, 1)
		local previous, current = mob.PreviousPosition, mob.Position
		local x = previous.X + (current.X - previous.X) * alpha
		local y = previous.Y + (current.Y - previous.Y) * alpha - ROOT_HEIGHT
		local z = previous.Z + (current.Z - previous.Z) * alpha

		-- Hareket yönüne dön (kısa yoldan).
		local dx, dz = current.X - previous.X, current.Z - previous.Z
		if dx * dx + dz * dz > 1e-4 then
			local target = math.atan2(-dx, -dz)
			local diff = (target - visual.Yaw + math.pi) % (2 * math.pi) - math.pi
			visual.Yaw += diff * turn
		end

		local pool = visual.Pool
		local rigs = pool.Rigs
		local rig = rigs and rigs[visual.Root]
		local roll = 0
		local near = false
		if focus then
			local fx, fz = x - focus.X, z - focus.Z
			local distSq = fx * fx + fz * fz
			if distSq < ANIM_DISTANCE_SQ then
				near = true
				local wave = math.sin((now + visual.Phase) * pool.BobSpeed)
				y += math.abs(wave) * pool.BobHeight
				roll = wave * pool.Wobble
				if rig and visual.Animate then
					animateRig(rig, pool, distSq, now)
				end
			end
		end
		if rig and rig.Walking and not (near and visual.Animate) then
			stopRig(rig)
		end

		n += 1
		moveParts[n] = visual.Root
		moveCFrames[n] = CFrame.new(x, y, z) * CFrame.Angles(0, visual.Yaw, roll) * pool.Offset
	end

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

function MobRenderer.GetStats(_self: typeof(MobRenderer))
	return { Rendered = renderedCount, Max = MAX_RENDERED, Cap = renderCap, Alive = MobSyncController:GetAliveCount() }
end

-- Sunucudaki mob Y'sinden (oyuncu kök yüksekliği) modelin tepesine kadar olan yükseklik.
function MobRenderer.GetHeadOffset(_self: typeof(MobRenderer), typeId: string): number
	return (topHeights[typeId] or ROOT_HEIGHT) - ROOT_HEIGHT
end

function MobRenderer:Init()
	local folder = Instance.new("Folder")
	folder.Name = "MobModels"
	folder.Parent = workspace
	modelsFolder = folder
	syncPools()
	ReplicatedStorage:GetAttributeChangedSignal("Map"):Connect(syncPools)
	ReplicatedStorage:GetAttributeChangedSignal("EndlessWave"):Connect(syncPools)

	-- Ölen mob bir sonraki seçimi beklemeden kaybolsun.
	MobSyncController:OnDespawn(function(mob)
		local visual = visualsBySlot[mob.Slot]
		if visual and visual.Uid == mob.Uid then
			release(visual)
		end
	end)
end

function MobRenderer:Start()
	-- MicroProfiler'da "Swarm.MobRenderer" olarak görünür.
	RunService.PreRender:Connect(function(dt)
		debug.profilebegin("Swarm.MobRenderer")
		render(dt)
		debug.profileend()
	end)
end

return MobRenderer
