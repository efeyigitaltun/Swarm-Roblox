--!strict
-- Mobların üstünde uçan hasar sayıları. Sadece görsel: sunucu her tick oyuncunun verdiği hasarları
-- (DamageNumbers, kaybolabilir) gönderir; kritik vuruşlar farklı renkte ve büyük yazılır.
--
--   * Havuz: Config.DamageNumbers.MaxVisible kadar görünmez parça + BillboardGui Init'te bir kez yaratılır.
--     Oyun sırasında Instance yaratılmaz/silinmez; dolunca en eski sayı yeniden kullanılır.
--   * Her karede sadece etkin sayılar güncellenir (konum BulkMoveTo ile tek çağrıda).
-- Ayarlar (renk, boyut, süre, sınırlar): Config/DamageNumbers.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local DamageProtocol = require(ReplicatedStorage.Shared.Net.DamageProtocol)
local MobProtocol = require(ReplicatedStorage.Shared.Net.MobProtocol)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local SettingsStore = require(script.Parent.Parent.Util.SettingsStore)
local MobRenderer = require(script.Parent.MobRenderer)

local SETTINGS = Config.DamageNumbers
local MAX_VISIBLE = SETTINGS.MaxVisible
local LIFETIME = SETTINGS.Lifetime

-- Görsel sabitler (denge değil).
local PARK = CFrame.new(0, 5000, 0)
local FADE_START = 0.55 -- ömrün bu oranından sonra solmaya başlar
local POP_TIME = 0.15 -- kritte büyüyüp küçülme süresi (sn)
local POP_SCALE = 1.5
local MAX_DISTANCE = 160 -- bundan uzaktaki sayılar çizilmez (stud)

type NumberVisual = {
	Part: BasePart,
	Label: TextLabel,
	Stroke: UIStroke,
	Scale: UIScale,
	Base: Vector3,
	Start: number,
	Crit: boolean,
	Active: boolean,
	Transparency: number,
}

local DamageNumberRenderer = {
	Name = "DamageNumberRenderer",
}

local visuals: { NumberVisual } = {}
local nextIndex = 1
local activeCount = 0
local random = Random.new()

-- Her karede yeniden kullanılan diziler.
local moveParts: { BasePart } = {}
local moveCFrames: { CFrame } = {}

local function format(damage: number): string
	if damage < 1000 then
		return tostring(damage)
	elseif damage < 1e6 then
		return string.format("%.1fK", damage / 1e3)
	end
	return string.format("%.1fM", damage / 1e6)
end

local function build(folder: Folder)
	for i = 1, MAX_VISIBLE do
		local part = Instance.new("Part")
		part.Name = `Number{i}`
		part.Size = Vector3.one * 0.1
		part.Transparency = 1
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.CFrame = PARK

		local gui = Instance.new("BillboardGui")
		gui.Name = "DamageGui"
		gui.Size = UDim2.fromOffset(160, 48)
		gui.AlwaysOnTop = true
		gui.LightInfluence = 0
		gui.MaxDistance = MAX_DISTANCE
		gui.ResetOnSpawn = false
		gui.Enabled = false
		gui.Parent = part

		local label = Instance.new("TextLabel")
		label.Name = "DamageLabel"
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBlack
		label.TextSize = SETTINGS.TextSize
		label.TextColor3 = SETTINGS.Color
		label.Text = ""
		label.Parent = gui

		local stroke = Instance.new("UIStroke")
		stroke.Color = SETTINGS.StrokeColor
		stroke.Thickness = 2
		stroke.Parent = label

		local scale = Instance.new("UIScale")
		scale.Parent = label

		part.Parent = folder
		visuals[i] = {
			Part = part,
			Label = label,
			Stroke = stroke,
			Scale = scale,
			Base = PARK.Position,
			Start = 0,
			Crit = false,
			Active = false,
			Transparency = 0,
		}
	end
end

local function show(typeIndex: number, x: number, y: number, z: number, damage: number, flags: number)
	local visual = visuals[nextIndex]
	nextIndex = nextIndex % MAX_VISIBLE + 1
	if not visual.Active then
		activeCount += 1
	end

	local crit = bit32.band(flags, DamageProtocol.FLAG_CRIT) ~= 0
	local teammate = bit32.band(flags, DamageProtocol.FLAG_TEAMMATE) ~= 0
	local typeId = MobProtocol.TypeIds[typeIndex]
	local head = if typeId then MobRenderer:GetHeadOffset(typeId) else 0
	local spread = SETTINGS.Spread
	visual.Base = Vector3.new(
		x + random:NextNumber(-spread, spread),
		y + head + SETTINGS.HeightOffset,
		z + random:NextNumber(-spread, spread)
	)
	visual.Start = os.clock()
	visual.Crit = crit
	visual.Active = true
	visual.Transparency = 0

	local label = visual.Label
	label.Text = format(damage)
	label.TextSize = if crit then SETTINGS.CritTextSize else SETTINGS.TextSize
	label.TextColor3 = if teammate then SETTINGS.TeammateColor elseif crit then SETTINGS.CritColor else SETTINGS.Color
	label.TextTransparency = 0
	visual.Stroke.Transparency = 0
	-- Kritik vuruşlar öne çıksın: üstte çizilir.
	label.ZIndex = if crit then 2 else 1
	visual.Scale.Scale = if crit then POP_SCALE else 1
	local gui = label.Parent :: BillboardGui
	gui.Enabled = true
end

local function render()
	if activeCount == 0 then
		return
	end
	local now = os.clock()
	local moveCount = 0
	for i = 1, MAX_VISIBLE do
		local visual = visuals[i]
		if visual.Active then
			local t = (now - visual.Start) / LIFETIME
			moveCount += 1
			moveParts[moveCount] = visual.Part
			if t >= 1 then
				visual.Active = false
				activeCount -= 1
				local gui = visual.Label.Parent :: BillboardGui
				gui.Enabled = false
				moveCFrames[moveCount] = PARK
			else
				local eased = 1 - (1 - t) * (1 - t)
				moveCFrames[moveCount] = CFrame.new(visual.Base + Vector3.new(0, SETTINGS.RiseHeight * eased, 0))
				if visual.Crit then
					local age = now - visual.Start
					visual.Scale.Scale = if age < POP_TIME then POP_SCALE - (POP_SCALE - 1) * (age / POP_TIME) else 1
				end
				local transparency = if t > FADE_START then (t - FADE_START) / (1 - FADE_START) else 0
				if math.abs(transparency - visual.Transparency) > 0.05 then
					visual.Transparency = transparency
					visual.Label.TextTransparency = transparency
					visual.Stroke.Transparency = transparency
				end
			end
		end
	end
	for i = moveCount + 1, #moveParts do
		moveParts[i] = nil
		moveCFrames[i] = nil
	end
	if moveCount > 0 then
		workspace:BulkMoveTo(moveParts, moveCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function DamageNumberRenderer:Init()
	if not SETTINGS.Enabled then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "DamageNumbers"
	build(folder)
	folder.Parent = workspace
end

function DamageNumberRenderer:Start()
	if not SETTINGS.Enabled then
		return
	end
	Remotes.DamageNumbers.OnClientEvent:Connect(function(packet: buffer)
		if typeof(packet) == "buffer" and SettingsStore.IsOn("DamageNumbers") then
			DamageProtocol.Decode(packet, show)
		end
	end)
	RunService.PreRender:Connect(function()
		debug.profilebegin("Swarm.DamageNumbers")
		render()
		debug.profileend()
	end)
end

return DamageNumberRenderer
