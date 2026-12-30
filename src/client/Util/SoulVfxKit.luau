--!strict
-- Soul yetenek görsellerinin ortak parçaları (sadece istemci): diken, blok ve top havuzu, kıvılcım, toz, ışık, parlama,
-- kamera sarsıntısı. BlastGodVFX, ArchwizardVFX, DevilChildVFX, HalfColdVFX, StrongestVFX, ThunderclapVFX, InsectPillarVFX, CrowNinjaVFX, FlamePillarVFX ve GodspeedVFX kullanır; yeni Soul görselleri de kendi havuzunu kurmaz.
-- Alınan parçanın yerini alan modül her kare Render listesine yazar; geri verilen parça sıradaki karede park yerine gider.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local ModelTemplate = require(script.Parent.ModelTemplate)
local SettingsStore = require(script.Parent.SettingsStore)

export type Kind = "Spike" | "Block" | "Ball"
export type Stroke = { From: Vector2, To: Vector2, Width: number, Spin: number, Bright: boolean } -- Spin: dönüş yönü ve payı
export type Prop = { Model: Model, Root: BasePart, Scale: number } -- assets/SoulWeapons kopyası, Root'uyla taşınır
export type Sigil = { Strokes: { Stroke }, Parts: { BasePart } }

local POOL: { [Kind]: number } = { Spike = 260, Block = 420, Ball = 180 } -- yetmezse eksik çizilir
local WHITE, YELLOW = Color3.fromRGB(255, 246, 207), Color3.fromRGB(255, 201, 58)
local ORANGE, RED = Color3.fromRGB(255, 122, 20), Color3.fromRGB(217, 58, 16)
local SOOT, DUST = Color3.fromRGB(36, 20, 16), Color3.fromRGB(150, 120, 95)
local THICK = 0.08 -- stud; yerdeki çizgilerin yüksekliği
local ARC_THICK = 0.1 -- stud; hilal kesiklerin kalınlığı
local FLASH_TIME, LIGHT_TIME = 0.06, 0.4 -- sn
local SHAKE_TIME = 0.35 -- sn
local SHAKE_NAME = "SwarmSoulShake"

local SoulVfxKit = {}

local free: { [Kind]: { BasePart } } = { Spike = {}, Block = {}, Ball = {} }
local parked: { [BasePart]: boolean } = {} -- sıradaki karede park yerine gidecekler
local flash: BasePart
local flashStart, flashSize = -1, 1
local flashAt = Vector3.zero
local emitterAnchor: BasePart
local embers: ParticleEmitter
local dust: ParticleEmitter
local light: PointLight
local lightStart, lightPower = -1, 0
local clock = 0

function SoulVfxKit.Park(part: BasePart)
	parked[part] = true
end

function SoulVfxKit.Unpark(part: BasePart)
	parked[part] = nil
end

function SoulVfxKit.Take(kind: Kind, color: Color3, neon: boolean): BasePart?
	local part = table.remove(free[kind])
	if part then
		parked[part] = nil
		part.Color, part.Transparency = color, 0
		part.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
	return part
end

function SoulVfxKit.Give(kind: Kind, part: BasePart)
	table.insert(free[kind], part)
	parked[part] = true
end

-- assets/SoulWeapons/<name> modelinden count kopya yapıp pool'a koyar (açılışta); model yoksa havuz boş kalır.
function SoulVfxKit.FillProps(pool: { Prop }, name: string, count: number, parent: Instance, park: CFrame)
	local template = ModelTemplate.FromAssets("SoulWeapons", name, name)
	for _ = 1, if template then count else 0 do
		local copy, root = ModelTemplate.CloneWithRoot(template :: Instance)
		local model = copy :: Model
		model:PivotTo(park)
		model.Parent = parent
		table.insert(pool, { Model = model, Root = root, Scale = 1 })
	end
end

function SoulVfxKit.TakeProp(pool: { Prop }, scale: number): Prop?
	local prop = table.remove(pool)
	if prop then
		parked[prop.Root] = nil
		if math.abs(prop.Scale - scale) > 0.02 then
			prop.Model:ScaleTo(scale)
			prop.Scale = scale
		end
	end
	return prop
end

function SoulVfxKit.GiveProp(pool: { Prop }, prop: Prop)
	table.insert(pool, prop)
	parked[prop.Root] = true
end

function SoulVfxKit.Embers(position: Vector3, count: number)
	emitterAnchor.CFrame = CFrame.new(position)
	embers:Emit(count)
end

function SoulVfxKit.Dust(position: Vector3, count: number)
	emitterAnchor.CFrame = CFrame.new(position)
	dust:Emit(count)
end

function SoulVfxKit.Light(position: Vector3, power: number)
	emitterAnchor.CFrame = CFrame.new(position)
	lightStart, lightPower = clock, power
end

function SoulVfxKit.Flash(now: number, position: Vector3, size: number)
	flashStart, flashAt, flashSize = now, position, size
end

function SoulVfxKit.EaseOut(share: number, power: number): number
	return 1 - (1 - math.clamp(share, 0, 1)) ^ power
end

-- Dibi origin'de, ucu turn'ün +Y'sinde duran diken. CornerWedge'in tepesi kendi +X -Z köşesindedir, eksene getirilir.
function SoulVfxKit.SpikeCFrame(origin: Vector3, turn: CFrame, size: Vector3): CFrame
	return CFrame.new(origin) * turn * CFrame.new(-size.X / 4, size.Y / 2, size.Z / 4)
end

-- Yerde halka: parçalar çember boyunca dizilir.
function SoulVfxKit.DrawRing(
	ring: { BasePart },
	center: Vector3,
	radius: number,
	height: number,
	thick: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number
): number
	local count = #ring
	local size = Vector3.new(2 * math.pi * radius / math.max(count, 1) * 1.05, height, thick)
	for k, part in ring do
		part.Size = size
		n += 1
		parts[n] = part
		cframes[n] = CFrame.new(center)
			* CFrame.Angles(0, 2 * math.pi * k / count, 0)
			* CFrame.new(0, height / 2, radius)
	end
	return n
end

-- Yerdeki desen: birim çemberdeki çizgiler. Bright olanlar ikinci renktedir.
function SoulVfxKit.TakeSigil(strokes: { Stroke }, color: Color3, bright: Color3): Sigil
	local parts = {}
	for _, stroke in strokes do
		local part = SoulVfxKit.Take("Block", if stroke.Bright then bright else color, true)
		if part == nil then
			break
		end
		table.insert(parts, part)
	end
	return { Strokes = strokes, Parts = parts }
end

-- Boy sadece gözle görülür (%3) değişince yazılır.
function SoulVfxKit.Fit(part: BasePart, size: Vector3)
	local old = part.Size
	local change = (old - size):Abs()
	if change.X > old.X * 0.03 or change.Y > old.Y * 0.03 or change.Z > old.Z * 0.03 then
		part.Size = size
	end
end

function SoulVfxKit.TakeBlocks(count: number, color: Color3, neon: boolean): { BasePart }
	local blocks = {}
	for _ = 1, count do
		local part = SoulVfxKit.Take("Block", color, neon)
		if part then
			table.insert(blocks, part)
		end
	end
	return blocks
end

function SoulVfxKit.GiveBlocks(blocks: { BasePart })
	for _, part in blocks do
		SoulVfxKit.Give("Block", part)
	end
end

function SoulVfxKit.ParkBlocks(
	blocks: { BasePart },
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	for _, part in blocks do
		n += 1
		parts[n] = part
		cframes[n] = park
	end
	return n
end

-- frame düzleminde yay (ön -Z, artı açı sağa), from'dan to'ya. tail: from ucu kalın, to ucu ince (iz); değilse iki uç ince.
function SoulVfxKit.DrawArc(
	blocks: { BasePart },
	frame: CFrame,
	radius: number,
	from: number,
	to: number,
	width: number,
	tail: boolean,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local count = #blocks
	if math.abs(to - from) < 0.05 or width < 0.04 then
		return SoulVfxKit.ParkBlocks(blocks, parts, cframes, n, park)
	end
	local long = math.abs(to - from) * radius / count * 1.12
	for k, part in blocks do
		local share = (k - 0.5) / count
		local taper = if tail then (1 - share) ^ 0.8 else math.sin(math.pi * share) ^ 0.7
		n += 1
		parts[n] = part
		SoulVfxKit.Fit(part, Vector3.new(long, ARC_THICK, math.max(width * taper, 0.05)))
		cframes[n] = frame * CFrame.Angles(0, -(from + (to - from) * share), 0) * CFrame.new(0, 0, -radius)
	end
	return n
end

-- thin: çizgi kalınlığının payı (sönerken incelir).
function SoulVfxKit.DrawSigil(
	sigil: Sigil,
	center: Vector3,
	radius: number,
	spin: number,
	thin: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local base = CFrame.new(center)
	for k, part in sigil.Parts do
		n += 1
		parts[n] = part
		if radius < 0.2 or thin < 0.05 then
			cframes[n] = park
			continue
		end
		local stroke = sigil.Strokes[k]
		local middle, along = (stroke.From + stroke.To) / 2 * radius, stroke.To - stroke.From
		SoulVfxKit.Fit(part, Vector3.new(along.Magnitude * radius, THICK, math.max(stroke.Width * radius * thin, 0.05)))
		cframes[n] = base
			* CFrame.Angles(0, spin * stroke.Spin, 0)
			* CFrame.new(middle.X, if stroke.Bright then 0.04 else 0, middle.Y)
			* CFrame.Angles(0, -math.atan2(along.Y, along.X), 0)
	end
	return n
end

-- size: yakındaki kayma (stud), range studda sıfırlanır. push: vuruşta kameranın öne atılması (stud).
function SoulVfxKit.Shake(position: Vector3, size: number, range: number, push: number?)
	local camera = workspace.CurrentCamera
	if camera == nil or camera.CameraType == Enum.CameraType.Scriptable or not SettingsStore.IsOn("ScreenShake") then
		return
	end
	local character = Players.LocalPlayer.Character
	local near = 1 - ((if character then character:GetPivot() else camera.CFrame).Position - position).Magnitude / range
	if near <= 0 then
		return
	end
	local started = os.clock()
	RunService:UnbindFromRenderStep(SHAKE_NAME)
	RunService:BindToRenderStep(SHAKE_NAME, Enum.RenderPriority.Camera.Value + 1, function()
		local age = os.clock() - started
		if age >= SHAKE_TIME or camera.CameraType == Enum.CameraType.Scriptable then
			RunService:UnbindFromRenderStep(SHAKE_NAME)
			return
		end
		-- Kamera betiği CFrame'i her kare yeniden yazar; kayma birikmez.
		local power = size * near * (1 - age / SHAKE_TIME)
		camera.CFrame *= CFrame.new(
			math.sin(age * 95) * power,
			math.cos(age * 120) * power,
			-(push or 0) * near * (1 - age / SHAKE_TIME) ^ 2
		)
	end)
end

-- Soul modüllerinin Render'ından önce çağrılır; yeni uzunluğu döner.
function SoulVfxKit.Render(now: number, parts: { BasePart }, cframes: { CFrame }, n: number, park: CFrame): number
	clock = now
	for part in parked do
		n += 1
		parts[n] = part
		cframes[n] = park
		parked[part] = nil
	end
	if flashStart >= 0 then
		n += 1
		parts[n] = flash
		if now < flashStart + FLASH_TIME then
			flash.Size = Vector3.one * flashSize * (1 + (now - flashStart) * 12)
			cframes[n] = CFrame.new(flashAt)
		else
			flashStart = -1
			cframes[n] = park
		end
	end
	if lightStart >= 0 then
		local share = (now - lightStart) / LIGHT_TIME
		light.Brightness = lightPower * math.max(1 - share, 0) ^ 2
		if share >= 1 then
			lightStart = -1
		end
	end
	return n
end

local function newPart(parent: Instance, className: string, name: string, park: CFrame): BasePart
	local part = Instance.new(className :: any) :: BasePart
	part.Name = name
	part.Size = Vector3.one
	part.Anchored = true
	part.CFrame = park
	ModelTemplate.QuietPart(part)
	part.Parent = parent
	return part
end

local function newEmitter(parent: Instance, name: string): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Enabled = false
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Parent = parent
	return emitter
end

function SoulVfxKit.Init(parent: Instance, park: CFrame)
	local folder = Instance.new("Folder")
	folder.Name = "SoulVfxKit"
	for kind, count in POOL do
		for _ = 1, count do
			local part = newPart(folder, if kind == "Spike" then "CornerWedgePart" else "Part", kind, park)
			if kind == "Ball" then
				(part :: Part).Shape = Enum.PartType.Ball
			end
			table.insert(free[kind], part)
		end
	end
	flash = newPart(folder, "Part", "Flash", park);
	(flash :: Part).Shape = Enum.PartType.Ball
	flash.Material, flash.Color = Enum.Material.Neon, WHITE

	emitterAnchor = newPart(folder, "Part", "Emitter", park)
	emitterAnchor.Transparency = 1
	local attachment = Instance.new("Attachment")
	attachment.Parent = emitterAnchor
	embers = newEmitter(attachment, "Embers")
	embers.Color = ColorSequence.new(YELLOW, RED)
	embers.LightEmission = 1
	embers.Size = NumberSequence.new(0.6, 0)
	embers.Lifetime = NumberRange.new(0.35, 0.9)
	embers.Speed = NumberRange.new(14, 42)
	embers.Drag = 3
	embers.Acceleration = Vector3.new(0, -30, 0)
	dust = newEmitter(attachment, "Dust")
	dust.Color = ColorSequence.new(DUST, SOOT)
	dust.Size = NumberSequence.new(2, 5)
	dust.Transparency = NumberSequence.new(0.45, 1)
	dust.Lifetime = NumberRange.new(0.5, 1)
	dust.Speed = NumberRange.new(12, 26)
	dust.SpreadAngle = Vector2.new(180, 12)
	dust.Drag = 3
	dust.Rotation = NumberRange.new(0, 360)
	light = Instance.new("PointLight")
	light.Color = ORANGE
	light.Range = 20
	light.Brightness = 0
	light.Shadows = false
	light.Parent = emitterAnchor
	folder.Parent = parent
end

return SoulVfxKit
