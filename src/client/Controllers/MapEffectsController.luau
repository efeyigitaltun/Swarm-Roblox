--!strict
-- Run haritasının canlı efektleri (Config/MapEffects), sadece istemcide ve sadece o harita Workspace'teyken:
--   * su katmanları yavaşça kayar (doku tekrarı kadar gidince başa döner),
--   * yürüyen oyuncunun ayağından kısa su halkası çıkar (havuzlu),
--   * arena sınırına yaklaşınca sınırın yakın kısmı kızıl parlar (görsel; oyuncuyu haritanın duvarı tutar),
--   * kamera suyun altına inmez (yansıma modeli alttan görünmesin).
-- Düşük detayda (dokunmatik cihaz, düşük grafik kalitesi, kapalı ışık efektleri) ikinci su katmanı çizilmez, köz
-- azalır, su halkası sadece oyuncunun kendisinde çıkar. Harita Workspace'ten çıkınca bağlantılar kapanır,
-- burada yaratılan parçalar silinir. Gökyüzü ve ışık sunucuda: SkyService (Config/Skies).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Maps = require(ReplicatedStorage.Shared.Progression.Maps)
local Types = require(ReplicatedStorage.Shared.Types)
local SettingsStore = require(script.Parent.Parent.Util.SettingsStore)

local SETTINGS = Config.MapEffects
local PART_WAIT = 30 -- sn; haritanın parçası bu sürede gelmezse o efekt çalışmaz
local RIPPLES = 16 -- havuzdaki halka
local RIPPLE_LIFT = 0.05 -- halka suyun bu kadar üstünde (titremesin)
local SEGMENTS = 120 -- sınır parıltısının parça sayısı
local SEGMENT_WIDTH = 0.12
local GROUND_REACH = 4.5 -- ayakları sudan bu kadar yüksekteki (zıplayan) oyuncudan halka çıkmaz
local CAMERA_STEP = "SwarmMapCamera"

local MapEffectsController = {
	Name = "MapEffectsController",
}

type Layer = { Part: BasePart, Base: CFrame, Config: Types.WaterLayer }
type Ripple = { Part: BasePart, Age: number }
type Segment = { Part: BasePart, Angle: number, Shown: boolean }
type Active = {
	Profile: Types.MapEffectProfile,
	Model: Instance,
	Folder: Folder,
	Center: Vector3, -- arenanın ortası, su yüzeyinde
	Layers: { Layer },
	Ripples: { Ripple },
	NextRipple: number,
	Segments: { Segment },
	Embers: ParticleEmitter?,
	Clock: number,
	Low: boolean,
	Connections: { RBXScriptConnection },
}

local active: Active? = nil
local token = 0 -- parçalar beklenirken harita değişirse eski kurulum bırakılır
local lastStep: { [Player]: Vector3 } = {}

local function isLow(): boolean
	if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then
		return true
	end
	if not SettingsStore.IsOn("LightEffects") then
		return true
	end
	local level = UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
	return level > 0 and level <= SETTINGS.LowQualityLevel -- 0 = otomatik
end

local function applyDetail(current: Active)
	local low = isLow()
	current.Low = low
	for _, layer in current.Layers do
		layer.Part.Transparency = if low then layer.Config.LowTransparency else layer.Config.Transparency
	end
	local embers = current.Embers
	if embers then
		embers.Rate = if low then current.Profile.Embers.LowRate else current.Profile.Embers.Rate
	end
end

local function effectPart(name: string, folder: Folder, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Transparency = 1
	part.Parent = folder
	return part
end

local function buildSegments(profile: Types.MapEffectProfile, center: Vector3, folder: Folder): { Segment }
	local boundary = profile.Boundary
	local segments: { Segment } = {}
	local length = 2 * boundary.Radius * math.tan(math.pi / SEGMENTS)
	for i = 1, SEGMENTS do
		local angle = (i - 0.5) * 2 * math.pi / SEGMENTS
		local part = effectPart("Sinir", folder, boundary.Color)
		part.Size = Vector3.new(SEGMENT_WIDTH, boundary.Height, length)
		part.CFrame = CFrame.new(center)
			* CFrame.Angles(0, -angle, 0)
			* CFrame.new(boundary.Radius, boundary.Height / 2, 0)
		segments[i] = { Part = part, Angle = angle, Shown = false }
	end
	return segments
end

local function stepWater(current: Active)
	for _, layer in current.Layers do
		if layer.Part.Transparency < 1 then
			local tile, velocity = layer.Config.Tile, layer.Config.Velocity
			local x, z = (velocity.X * current.Clock) % tile, (velocity.Y * current.Clock) % tile
			layer.Part.CFrame = layer.Base + Vector3.new(x - tile / 2, 0, z - tile / 2)
		end
	end
end

local function spawnRipple(current: Active, position: Vector3)
	if #current.Ripples == 0 then
		return
	end
	local ripple = current.Ripples[current.NextRipple]
	current.NextRipple = current.NextRipple % #current.Ripples + 1
	ripple.Age = 0
	ripple.Part.Position = Vector3.new(position.X, current.Center.Y + RIPPLE_LIFT, position.Z)
end

local function stepRipples(current: Active, delta: number)
	local config = current.Profile.Ripple
	for _, player in Players:GetPlayers() do
		if current.Low and player ~= Players.LocalPlayer then
			continue
		end
		local character = player.Character
		local root = character and character.PrimaryPart
		if root == nil then
			lastStep[player] = nil
			continue
		end
		local position = root.Position
		local last = lastStep[player]
		if last == nil then
			lastStep[player] = position
			continue
		end
		local dx, dz = position.X - last.X, position.Z - last.Z
		if dx * dx + dz * dz >= config.Stride * config.Stride then
			lastStep[player] = position
			if position.Y - current.Center.Y < GROUND_REACH then
				spawnRipple(current, position)
			end
		end
	end
	for _, ripple in current.Ripples do
		if ripple.Age < config.Life then
			ripple.Age += delta
			local k = math.min(ripple.Age / config.Life, 1)
			local radius = config.StartRadius + (config.EndRadius - config.StartRadius) * (1 - (1 - k) * (1 - k))
			ripple.Part.Size = Vector3.new(radius * 2, ripple.Part.Size.Y, radius * 2)
			ripple.Part.Transparency = config.Transparency + (1 - config.Transparency) * k
		end
	end
end

local function stepBoundary(current: Active)
	local config = current.Profile.Boundary
	local character = (Players.LocalPlayer :: Player).Character
	local root = character and character.PrimaryPart
	local strength, angle = 0, 0
	if root then
		local offset = root.Position - current.Center
		local distance = math.sqrt(offset.X * offset.X + offset.Z * offset.Z)
		strength = math.clamp(1 - (config.Radius - distance) / config.Near, 0, 1)
		angle = math.atan2(offset.Z, offset.X)
	end
	for _, segment in current.Segments do
		local glow = 0
		if strength > 0 then
			local turn = math.abs((segment.Angle - angle + math.pi) % (2 * math.pi) - math.pi)
			glow = strength * math.max(1 - turn * config.Radius / config.Spread, 0)
		end
		if glow > 0 then
			segment.Part.Transparency = 1 - (1 - config.Transparency) * glow
			segment.Shown = true
		elseif segment.Shown then
			segment.Part.Transparency = 1
			segment.Shown = false
		end
	end
end

local function step(delta: number)
	local current = active
	if current == nil then
		return
	end
	current.Clock += delta
	stepWater(current)
	stepRipples(current, delta)
	stepBoundary(current)
end

local function liftCamera()
	local current, camera = active, workspace.CurrentCamera
	if current == nil or camera == nil then
		return
	end
	local lowest = current.Center.Y + current.Profile.SurfaceClearance
	local frame = camera.CFrame
	if frame.Position.Y < lowest then
		camera.CFrame = frame + Vector3.new(0, lowest - frame.Position.Y, 0)
	end
end

local function stop()
	token += 1
	local current = active
	if current == nil then
		return
	end
	active = nil
	RunService:UnbindFromRenderStep(CAMERA_STEP)
	for _, connection in current.Connections do
		connection:Disconnect()
	end
	for _, layer in current.Layers do
		layer.Part.CFrame = layer.Base
	end
	current.Folder:Destroy()
	table.clear(lastStep)
end

-- Haritanın içinde adla arar; StreamingEnabled'da parça sonradan gelebilir.
local function waitFor(model: Instance, name: string): Instance?
	local deadline = os.clock() + PART_WAIT
	local found = model:FindFirstChild(name, true)
	while found == nil and model.Parent == workspace and os.clock() < deadline do
		task.wait(0.25)
		found = model:FindFirstChild(name, true)
	end
	return found
end

local function start(model: Instance, profile: Types.MapEffectProfile)
	token += 1
	local mine = token
	local area = waitFor(model, Config.Maps.MobAreaName)
	local layers: { Layer } = {}
	for _, config in profile.Water do
		local part = waitFor(model, config.Name)
		if part and part:IsA("BasePart") then
			table.insert(layers, { Part = part, Base = part.CFrame, Config = config })
		end
	end
	local template = waitFor(model, profile.Ripple.Template)
	local emberPart = waitFor(model, profile.Embers.Name)
	if token ~= mine or model.Parent ~= workspace then
		return
	end
	if area == nil or not area:IsA("BasePart") then
		warn(`[MapEffects] {model.Name}: {Config.Maps.MobAreaName} parçası yok, harita efektleri çalışmıyor`)
		return
	end

	local folder = Instance.new("Folder")
	folder.Name = "MapEffects"
	folder.Parent = workspace
	local center = area.Position -- MobArea parçasının ortası su yüzeyindedir
	local ripples: { Ripple } = {}
	if template and template:IsA("BasePart") then
		for i = 1, RIPPLES do
			local part = template:Clone()
			part.Color = profile.Ripple.Color
			part.Transparency = 1
			part.Parent = folder
			ripples[i] = { Part = part, Age = math.huge }
		end
	end
	local current: Active = {
		Profile = profile,
		Model = model,
		Folder = folder,
		Center = center,
		Layers = layers,
		Ripples = ripples,
		NextRipple = 1,
		Segments = buildSegments(profile, center, folder),
		Embers = if emberPart then emberPart:FindFirstChildOfClass("ParticleEmitter") else nil,
		Clock = 0,
		Low = false,
		Connections = {},
	}
	active = current
	applyDetail(current)
	local function refreshDetail()
		applyDetail(current)
	end
	local quality = UserSettings():GetService("UserGameSettings")
	table.insert(current.Connections, quality:GetPropertyChangedSignal("SavedQualityLevel"):Connect(refreshDetail))
	table.insert(current.Connections, UserInputService:GetPropertyChangedSignal("MouseEnabled"):Connect(refreshDetail))
	table.insert(current.Connections, RunService.Heartbeat:Connect(step))
	RunService:BindToRenderStep(CAMERA_STEP, Enum.RenderPriority.Camera.Value + 1, liftCamera)
end

-- Etkin haritaya göre efektleri açar ya da kapatır.
local function update()
	local mapId = ReplicatedStorage:GetAttribute("Map")
	local profile = if type(mapId) == "string" then SETTINGS.Maps[mapId] else nil
	local model = if profile and ReplicatedStorage:GetAttribute("ServerRole") == "Run"
		then workspace:FindFirstChild(Maps.Resolve(mapId).ModelName)
		else nil
	if active and active.Model == model then
		return
	end
	stop()
	-- Yer tutucu arenada efekt parçaları yoktur.
	if profile and model and model:GetAttribute("SwarmPlaceholder") ~= true then
		task.spawn(start, model, profile)
	end
end

function MapEffectsController:Init() end

function MapEffectsController:Start()
	local names: { [string]: boolean } = {}
	for _, map in Config.Maps.Maps do
		if SETTINGS.Maps[map.Id] then
			names[map.ModelName] = true
		end
	end
	local function onChild(child: Instance)
		if names[child.Name] then
			task.defer(update)
		end
	end
	workspace.ChildAdded:Connect(onChild)
	workspace.ChildRemoved:Connect(onChild)
	ReplicatedStorage:GetAttributeChangedSignal("Map"):Connect(update)
	ReplicatedStorage:GetAttributeChangedSignal("ServerRole"):Connect(update)
	Players.PlayerRemoving:Connect(function(player)
		lastStep[player] = nil
	end)
	SettingsStore.Observe("LightEffects", function()
		if active then
			applyDetail(active)
		end
	end)
	update()
end

return MapEffectsController
