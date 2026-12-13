--!strict
-- Mob modellerini havuzdan çizer. Sadece görsel: oyun mantığı yok, sunucuya bir şey göndermez.
--
--   * Model havuzu: her mob tipi için MaxRenderedMobs kadar model Init'te bir kez klonlanır.
--     Oyun sırasında Instance yaratılmaz/silinmez; boştaki modeller PARK konumunda bekler.
--   * En yakınlar önce: RenderRefreshInterval'da bir, oyuncuya en yakın MaxRenderedMobs mob seçilir.
--   * İnterpolasyon: sunucu 15 Hz gönderir; her mob son iki konumu arasında bir tick gecikmeyle
--     yumuşakça kaydırılır.
--   * Animasyon sadece AnimationDistance içindeki moblarda (şimdilik yer tutucu zıplama).
--
-- Model sözleşmesi (Kişi 3): ReplicatedStorage.Assets.Mobs.<ModelName>, kök parça adı "Root",
-- pivot ayak hizasında. Model yoksa tip için basit bir yer tutucu top kullanılır.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local ModelTemplate = require(script.Parent.Parent.Util.ModelTemplate)
local MobSyncController = require(script.Parent.MobSyncController)

type ClientMob = MobSyncController.ClientMob

type TypePool = {
	Free: { BasePart },
	FreeCount: number,
	Offset: CFrame, -- pivot (ayak) -> Root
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
}

-- Görsel sabitler (denge değil).
local PARK = CFrame.new(0, 5000, 0)
local ROOT_HEIGHT = 3 -- sunucudaki mob Y'si oyuncu kök parçası yüksekliğinde; modeli yere indir
local TURN_SPEED = 12 -- yönelme yumuşatması (1/sn)
local BOB_HEIGHT = 0.35
local BOB_SPEED = 9

local SETTINGS = Config.Swarm
local STEP = 1 / SETTINGS.TickRate
local MAX_RENDERED = math.min(SETTINGS.MaxRenderedMobs, SETTINGS.MaxMobs)
local MIN_RENDERED = math.min(SETTINGS.MinRenderedMobs, MAX_RENDERED)
local BOSS_COPIES = 2 -- boss tipi başına havuzdaki model
-- Kalite ayarı: anlık üst sınır. Havuz MAX_RENDERED kadar; FPS düşükse daha azı çizilir.
local renderCap = MAX_RENDERED
local qualityTimer, qualityFrames = 0, 0
local ANIM_DISTANCE_SQ = SETTINGS.AnimationDistance * SETTINGS.AnimationDistance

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

local function buildPools(folder: Folder)
	for typeId in Config.Units do
		local template, offset = buildTemplate(typeId)
		-- Aynı anda en fazla birkaç boss olur.
		local copies = if Config.Bosses[typeId] then BOSS_COPIES else MAX_RENDERED
		local pool: TypePool = { Free = {}, FreeCount = 0, Offset = offset }
		local typeFolder = Instance.new("Folder")
		typeFolder.Name = typeId
		for i = 1, copies do
			local copy, root = ModelTemplate.CloneWithRoot(template)
			copy.Name = `{typeId}_{i}`
			if copy:IsA("Model") then
				copy:PivotTo(PARK)
			else
				root.CFrame = PARK
			end
			copy.Parent = typeFolder
			pool.FreeCount += 1
			pool.Free[pool.FreeCount] = root
		end
		typeFolder.Parent = folder
		pools[typeId] = pool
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
	pool.FreeCount += 1
	pool.Free[pool.FreeCount] = visual.Root
	parkCount += 1
	parkQueue[parkCount] = visual.Root
	visualsBySlot[visual.Slot] = nil
end

local function assign(mob: ClientMob)
	local pool = pools[mob.TypeId]
	if pool == nil or pool.FreeCount == 0 or renderedCount >= renderCap then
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
	if n > renderCap then
		table.sort(candidates, byDistance)
	end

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
	for k = 1, math.min(n, renderCap) do
		local mob = candidates[k]
		if visualsBySlot[mob.Slot] == nil then
			assign(mob)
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

		if focus then
			local fx, fz = x - focus.X, z - focus.Z
			if fx * fx + fz * fz < ANIM_DISTANCE_SQ then
				y += math.abs(math.sin((now + visual.Phase) * BOB_SPEED)) * BOB_HEIGHT
			end
		end

		n += 1
		moveParts[n] = visual.Root
		moveCFrames[n] = CFrame.new(x, y, z) * CFrame.Angles(0, visual.Yaw, 0) * visual.Pool.Offset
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
	buildPools(folder)
	folder.Parent = workspace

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
