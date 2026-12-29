--!strict
-- Blast God'ın görselleri (sadece istemci, hasar yok):
--   * Leap (Q): eldivenler kollarda belirir, karakter Util/BlastGodPose hareketini oynar, avuçlardan ateş çıkar;
--     yükseklik eğrisi DashController'da.
--   * Blast: "HowitzerBlast" inişi (sivri siyah-turuncu patlama, halka, taşlar, yanık izi) ve "SweatBlast" pasifi (küçüğü).
-- Bütün parçalar Init'te havuza alınır; yerlerini ProjectileRenderer'ın kare döngüsü taşır (Render).
-- Eldiven modelleri: assets/SoulWeapons/BlastCuff*, BlastHand* (kök, kolun / elin ortasıdır; "Bar1..3" dolum çubukları).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local BlastGodPose = require(script.Parent.BlastGodPose)
local ModelTemplate = require(script.Parent.ModelTemplate)
local SettingsStore = require(script.Parent.SettingsStore)

type PartPool = { Free: { BasePart } }
type Joint = { Motor: any, Rest: CFrame, Base: CFrame, Written: CFrame? } -- Motor6D ya da AnimationConstraint (ikisinde de Transform)
type Glove = { Model: Model, Root: BasePart, Bars: { BasePart }, Scale: number, Kind: string }
type Leap = {
	UserId: number,
	Character: Model,
	Root: BasePart,
	Start: number,
	Ground: Vector3,
	Joints: { [string]: Joint },
	Gloves: { { Glove: Glove, Limb: BasePart, Offset: CFrame } },
	Hands: { { Limb: BasePart, Palm: CFrame } },
	Jets: { BasePart },
	Ring: { BasePart },
	Emptied: boolean,
	Dusted: boolean,
	Sparked: number,
}
type Spike = { Part: BasePart, Turn: CFrame, Length: number, Width: number, Layer: number, Flat: boolean }
type Rock = { Part: BasePart, Angle: number, Out: number, Up: number, Spin: number }
type Blast = {
	Center: Vector3,
	Radius: number,
	Start: number,
	Life: number,
	Spikes: { Spike },
	Ring: { BasePart },
	Rocks: { Rock },
}

local WHITE, YELLOW = Color3.fromRGB(255, 246, 207), Color3.fromRGB(255, 201, 58)
local ORANGE, RED = Color3.fromRGB(255, 122, 20), Color3.fromRGB(217, 58, 16)
local SOOT, STONE = Color3.fromRGB(36, 20, 16), Color3.fromRGB(107, 80, 56)
local DUST = Color3.fromRGB(150, 120, 95)
local BAR_ON, BAR_OFF = Color3.fromRGB(255, 138, 28), Color3.fromRGB(58, 42, 34)

local CASTERS = 4 -- aynı anda eldivenle çizilen oyuncu
local SPIKES, BLOCKS = 260, 110 -- havuz; yetmezse eksik çizilir
local LIFE_BIG, LIFE_SMALL = 1.7, 0.4 -- sn
local MIN_BIG = 12 -- stud; bundan geniş patlama taş, halka ve yanık izi bırakır
local GROW, ERODE_AT, ERODE = 0.12, 0.15, 0.28 -- sn: açılma, incelmenin başlangıcı ve süresi
local SCORCH_UNTIL = 1.2 -- sn; yanık izi sonra küçülür
local RING_TIME, RING_COUNT, RING_SMALL = 0.3, 32, 14
local ROCKS, GRAVITY = 14, 90 -- adet, stud/sn²
local SHAKE_TIME, SHAKE_SIZE, SHAKE_RANGE = 0.35, 0.8, 70 -- sn, stud, stud
local SHAKE_NAME = "SwarmBlastGodShake"
local LIGHT_TIME = 0.4 -- sn
-- Avuç ateşi: kalkış ve dalış (poz zamanı, sn).
local LIFT_FROM, LIFT_TO, DIVE_FROM, DIVE_TO = 0.1, 0.36, 0.58, 0.735
local CHARGE_FROM, CHARGE_TO = 0.735, 0.8 -- avuçlar yerdeyken zemin parlar
local JET = 7 -- stud

-- Patlamanın katmanları: parça sayısı (büyük, küçük), boy ve genişlik (yarıçapın payı), yükselme açısı, gecikme (sn).
type Layer = {
	Color: Color3,
	Neon: boolean,
	Big: number,
	Small: number,
	From: number,
	To: number,
	Width: number,
	Low: number,
	High: number,
	Delay: number,
	Fade: number?, -- yerdeki yıldızın sönme süresi; yoksa havadaki diken
	Lift: number,
}
local LAYERS: { Layer } = {
	{
		Color = SOOT,
		Neon = false,
		Big = 22,
		Small = 4,
		From = 0.68,
		To = 1,
		Width = 0.1,
		Low = 4,
		High = 58,
		Delay = 0,
		Lift = 0,
	},
	{
		Color = RED,
		Neon = true,
		Big = 22,
		Small = 5,
		From = 0.6,
		To = 0.9,
		Width = 0.1,
		Low = 5,
		High = 66,
		Delay = 0,
		Lift = 0,
	},
	{
		Color = ORANGE,
		Neon = true,
		Big = 18,
		Small = 5,
		From = 0.44,
		To = 0.72,
		Width = 0.1,
		Low = 6,
		High = 74,
		Delay = 0.012,
		Lift = 0,
	},
	{
		Color = YELLOW,
		Neon = true,
		Big = 12,
		Small = 4,
		From = 0.28,
		To = 0.48,
		Width = 0.1,
		Low = 8,
		High = 82,
		Delay = 0.024,
		Lift = 0,
	},
	{
		Color = SOOT,
		Neon = false,
		Big = 18,
		Small = 0,
		From = 0.8,
		To = 1,
		Width = 0.15,
		Low = 0,
		High = 0,
		Delay = 0,
		Fade = 0.5,
		Lift = 0.03,
	},
	{
		Color = RED,
		Neon = true,
		Big = 14,
		Small = 0,
		From = 0.5,
		To = 0.8,
		Width = 0.12,
		Low = 0,
		High = 0,
		Delay = 0,
		Fade = 0.9,
		Lift = 0.07,
	},
	{
		Color = YELLOW,
		Neon = true,
		Big = 10,
		Small = 0,
		From = 0.25,
		To = 0.42,
		Width = 0.09,
		Low = 0,
		High = 0,
		Delay = 0,
		Fade = 0.65,
		Lift = 0.11,
	},
}
local BLASTS = { HowitzerBlast = true, SweatBlast = true }
local FLAT_HEIGHT = 0.06 -- stud
local SIDES = { "Right", "Left" }
-- Elde avucun yeri; +Y'si ateşin yönü.
local PALM = CFrame.new(0, -0.03, 0.3) * CFrame.Angles(math.pi / 2, 0, 0)
-- R6 kolunda önkol ve el parçası yoktur; eldiven kolun altına oturur.
local R6_CUFF, R6_HAND = CFrame.new(0, -0.35, 0), CFrame.new(0, -1.02, 0)

local BlastGodVFX = {}

local spikes: PartPool = { Free = {} }
local blocks: PartPool = { Free = {} }
local gloves: { [string]: { Glove } } = {}
local leaps: { Leap } = {}
local blasts: { Blast } = {}
local parked: { [BasePart]: boolean } = {} -- sıradaki karede park yerine gidecekler
local flash: BasePart
local flashUntil = 0
local flashStart = 0
local flashAt = Vector3.zero
local flashSize = 1
local emitterAnchor: BasePart
local embers: ParticleEmitter
local dust: ParticleEmitter
local light: PointLight
local lightStart = -1
local lightPower = 0
local clock = 0
local pose: { [string]: CFrame } = {}
local random = Random.new()

function BlastGodVFX.IsBlast(name: string?): boolean
	return name ~= nil and (BLASTS :: any)[name] == true
end

local function take(pool: PartPool, color: Color3, neon: boolean): BasePart?
	local part = table.remove(pool.Free)
	if part then
		parked[part] = nil
		part.Color = color
		part.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
	return part
end

local function give(pool: PartPool, part: BasePart)
	table.insert(pool.Free, part)
	parked[part] = true
end

local function emit(emitter: ParticleEmitter, position: Vector3, count: number)
	emitterAnchor.CFrame = CFrame.new(position)
	emitter:Emit(count)
end

local function lit(position: Vector3, power: number)
	emitterAnchor.CFrame = CFrame.new(position)
	lightStart, lightPower = clock, power
end

-- Dibi origin'de, ucu turn'ün +Y'sinde duran diken. CornerWedge'in tepesi kendi +X -Z köşesindedir, eksene getirilir.
local function spikeCFrame(origin: Vector3, turn: CFrame, size: Vector3): CFrame
	return CFrame.new(origin) * turn * CFrame.new(-size.X / 4, size.Y / 2, size.Z / 4)
end

-- Q -------------------------------------------------------------------------------------------
-- Eklemi çevirdiği parçadan bulur (R15: Motor6D ya da AnimationConstraint).
local function jointsOf(character: Model): { [string]: Joint }
	local joints: { [string]: Joint } = {}
	for _, object in character:GetDescendants() do
		local limb: Instance?
		local rest = CFrame.identity
		if object:IsA("Motor6D") then
			limb, rest = object.Part1, object.C0.Rotation
		elseif object:IsA("AnimationConstraint") and object.Attachment0 and object.Attachment1 then
			limb, rest = object.Attachment1.Parent, object.Attachment0.CFrame.Rotation
		end
		if limb and limb.Parent == character and table.find(BlastGodPose.Joints, limb.Name) then
			joints[limb.Name] = { Motor = object, Rest = rest, Base = (object :: any).Transform }
		end
	end
	return joints
end

local function setBars(leap: Leap, color: Color3, material: Enum.Material)
	for _, worn in leap.Gloves do
		for _, bar in worn.Glove.Bars do
			bar.Color, bar.Material = color, material
		end
	end
end

local function wear(leap: Leap, kind: string, limb: BasePart, offset: CFrame, scale: number)
	local glove = table.remove(gloves[kind])
	if glove == nil then
		return
	end
	parked[glove.Root] = nil
	if math.abs(glove.Scale - scale) > 0.02 then
		glove.Model:ScaleTo(scale)
		glove.Scale = scale
	end
	table.insert(leap.Gloves, { Glove = glove, Limb = limb, Offset = offset })
end

local function finish(index: number)
	local leap = leaps[index]
	for _, joint in leap.Joints do
		if joint.Written and joint.Motor.Parent and joint.Motor.Transform == joint.Written then
			joint.Motor.Transform = joint.Base
		end
	end
	for _, worn in leap.Gloves do
		table.insert(gloves[worn.Glove.Kind], worn.Glove)
		parked[worn.Glove.Root] = true
	end
	for _, part in leap.Jets do
		give(spikes, part)
	end
	for _, part in leap.Ring do
		give(blocks, part)
	end
	table.remove(leaps, index)
end

local function castTime(): number
	local skill = Config.Souls["soul_blast_god"].Skill
	return math.max(skill and skill.CastTime or 0, 0.1)
end

-- groundY: oyuncunun altındaki zemin.
function BlastGodVFX.Leap(now: number, userId: number, root: BasePart, groundY: number)
	local character = root.Parent
	if character == nil or not character:IsA("Model") then
		return
	end
	for index = #leaps, 1, -1 do
		if leaps[index].UserId == userId then
			finish(index)
		end
	end
	local leap: Leap = {
		UserId = userId,
		Character = character,
		Root = root,
		Start = now,
		Ground = Vector3.new(root.Position.X, groundY, root.Position.Z),
		Joints = jointsOf(character),
		Gloves = {},
		Hands = {},
		Jets = {},
		Ring = {},
		Emptied = false,
		Dusted = false,
		Sparked = 0,
	}
	for _, side in SIDES do
		local arm, hand = character:FindFirstChild(side .. "LowerArm"), character:FindFirstChild(side .. "Hand")
		if arm and hand and arm:IsA("BasePart") and hand:IsA("BasePart") then
			local scale = math.clamp(arm.Size.Y / 1.05, 0.6, 1.6)
			wear(leap, "BlastCuff" .. side, arm, CFrame.identity, scale)
			wear(leap, "BlastHand" .. side, hand, CFrame.identity, scale)
			table.insert(leap.Hands, { Limb = hand, Palm = PALM })
		else
			local whole = character:FindFirstChild(side .. " Arm")
			if whole and whole:IsA("BasePart") then
				wear(leap, "BlastCuff" .. side, whole, R6_CUFF, 1)
				wear(leap, "BlastHand" .. side, whole, R6_HAND, 1)
				table.insert(leap.Hands, { Limb = whole, Palm = R6_HAND * PALM })
			end
		end
	end
	setBars(leap, BAR_ON, Enum.Material.Neon)
	for _ = 1, #leap.Hands do
		for _, color in { RED, ORANGE, YELLOW } do
			local jet = take(spikes, color, true)
			if jet then
				table.insert(leap.Jets, jet)
			end
		end
	end
	for _ = 1, RING_SMALL do
		local block = take(blocks, DUST, false)
		if block then
			table.insert(leap.Ring, block)
		end
	end
	table.insert(leaps, leap)
end

-- Eklemler fizikten hemen önce yazılır: animasyonun o karedeki pozunun üstüne gelir.
local function applyPoses()
	for _, leap in leaps do
		local time = BlastGodPose.Time(clock - leap.Start, castTime())
		local weight = BlastGodPose.Weight(time)
		local drop = BlastGodPose.Sample(time, pose)
		local humanoid = leap.Character:FindFirstChildOfClass("Humanoid")
		local height = if humanoid then (humanoid.HipHeight + leap.Root.Size.Y / 2) / 3 else 1
		for name, joint in leap.Joints do
			local motor = joint.Motor
			if motor.Transform ~= joint.Written then
				joint.Base = motor.Transform
			end
			local goal = pose[name]
			if name == "LowerTorso" then
				goal = CFrame.new(0, drop * height, 0) * goal
			end
			-- Poz, bağlı olduğu parçanın eksenlerindedir.
			motor.Transform = joint.Base:Lerp(joint.Rest:Inverse() * goal * joint.Rest, weight)
			joint.Written = motor.Transform
		end
	end
end

local function jetLength(time: number): number
	if time > LIFT_FROM and time < LIFT_TO then
		local spent = math.max((time - 0.15) / (LIFT_TO - 0.15), 0)
		return JET * (1 - spent ^ 1.5) * math.min((time - LIFT_FROM + 0.01) / 0.03, 1)
	elseif time > DIVE_FROM and time < DIVE_TO then
		return JET * 1.1 * math.min((time - DIVE_FROM) / 0.05, 1) * random:NextNumber(0.85, 1.1)
	end
	return 0
end

-- Yerde halka: parçalar çember boyunca dizilir.
local function drawRing(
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

local function easeOut(share: number, power: number): number
	return 1 - (1 - math.clamp(share, 0, 1)) ^ power
end

local function renderLeap(
	leap: Leap,
	now: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local time = BlastGodPose.Time(now - leap.Start, castTime())
	for _, worn in leap.Gloves do
		n += 1
		parts[n] = worn.Glove.Root
		cframes[n] = worn.Limb.CFrame * worn.Offset
	end

	local length = jetLength(time)
	for k, jet in leap.Jets do
		local hand = leap.Hands[(k - 1) // 3 + 1]
		local layer = (k - 1) % 3
		n += 1
		parts[n] = jet
		if length <= 0.1 or hand == nil then
			cframes[n] = park
			continue
		end
		local size = Vector3.new(1.5 - 0.4 * layer, length * (1 - 0.22 * layer), 1.5 - 0.4 * layer)
		jet.Size = size
		local palm = hand.Limb.CFrame * hand.Palm
		local turn = palm.Rotation * CFrame.Angles(0, random:NextNumber(0, 2 * math.pi), 0)
		cframes[n] = spikeCFrame(palm.Position, turn, size)
	end

	-- Yerdeki halka: kalkışta açılır, avuçlar inince yeniden parlar.
	local lift, charge = (time - 0.12) / LIFT_TO, (time - CHARGE_FROM) / (CHARGE_TO - CHARGE_FROM)
	if lift > 0 and lift < 1 then
		n = drawRing(leap.Ring, leap.Ground, 1 + 8 * easeOut(lift * 1.2, 3), 0.5 * (1 - lift), 0.5, parts, cframes, n)
	elseif charge >= 0 and charge < 1 then
		local at = leap.Root.Position
		local center = Vector3.new(at.X, leap.Ground.Y, at.Z)
		for _, block in leap.Ring do
			block.Color, block.Material = YELLOW, Enum.Material.Neon
		end
		n = drawRing(leap.Ring, center, 2.5 + 3 * charge, 0.15, 0.9, parts, cframes, n)
	else
		for _, block in leap.Ring do
			n += 1
			parts[n] = block
			cframes[n] = park
		end
	end

	if not leap.Dusted and time >= 0.12 then
		leap.Dusted = true
		emit(dust, leap.Ground + Vector3.new(0, 0.5, 0), 14)
		lit(leap.Ground + Vector3.new(0, 3, 0), 1.2)
	end
	-- Tepedeyken avuçlarda çıtırtı.
	if time > 0.38 and time < DIVE_FROM and now - leap.Sparked > 0.04 then
		leap.Sparked = now
		for _, hand in leap.Hands do
			emit(embers, (hand.Limb.CFrame * hand.Palm).Position, 2)
		end
	end
	if not leap.Emptied and time >= CHARGE_TO then
		leap.Emptied = true
		setBars(leap, BAR_OFF, Enum.Material.SmoothPlastic)
	end
	return n
end

-- Patlama ---------------------------------------------------------------------------------------
local function shake(position: Vector3)
	local camera = workspace.CurrentCamera
	if camera == nil or camera.CameraType == Enum.CameraType.Scriptable or not SettingsStore.IsOn("ScreenShake") then
		return
	end
	local character = Players.LocalPlayer.Character
	local near = 1
		- ((if character then character:GetPivot() else camera.CFrame).Position - position).Magnitude / SHAKE_RANGE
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
		local power = SHAKE_SIZE * near * (1 - age / SHAKE_TIME)
		camera.CFrame *= CFrame.new(math.sin(age * 95) * power, math.cos(age * 120) * power, 0)
	end)
end

function BlastGodVFX.Blast(now: number, name: string, center: Vector3, radius: number)
	local big = radius >= MIN_BIG
	local blast: Blast = {
		Center = center,
		Radius = radius,
		Start = now,
		Life = if big then LIFE_BIG else LIFE_SMALL,
		Spikes = {},
		Ring = {},
		Rocks = {},
	}
	for index, layer in LAYERS do
		local count = if big then layer.Big else layer.Small
		for k = 1, count do
			local part = take(spikes, layer.Color, layer.Neon)
			if part == nil then
				break
			end
			local yaw = 2 * math.pi * (k + random:NextNumber(-0.35, 0.35)) / count
			local rise = math.rad(random:NextNumber(layer.Low, layer.High))
			table.insert(blast.Spikes, {
				Part = part,
				Turn = CFrame.Angles(0, yaw, 0) * CFrame.Angles(math.pi / 2 - rise, 0, 0),
				Length = radius * random:NextNumber(layer.From, layer.To),
				Width = radius * layer.Width * random:NextNumber(0.7, 1.2),
				Layer = index,
				Flat = layer.Fade ~= nil,
			})
		end
	end
	if big then
		for _ = 1, RING_COUNT do
			local block = take(blocks, YELLOW, true)
			if block then
				table.insert(blast.Ring, block)
			end
		end
		for _ = 1, ROCKS do
			local rock = take(blocks, STONE, false)
			if rock then
				rock.Size = Vector3.one * random:NextNumber(0.5, 1.3)
				table.insert(blast.Rocks, {
					Part = rock,
					Angle = random:NextNumber(0, 2 * math.pi),
					Out = radius * random:NextNumber(0.55, 1.35),
					Up = random:NextNumber(20, 40),
					Spin = random:NextNumber(5, 10),
				})
			end
		end
		flashStart, flashUntil = now, now + 0.06
		flashAt, flashSize = center + Vector3.new(0, 1.5, 0), radius * 0.35
		emit(embers, center + Vector3.new(0, 2, 0), 36)
		emit(dust, center + Vector3.new(0, 1, 0), 26)
		lit(center + Vector3.new(0, 4, 0), 3)
		shake(center)
	else
		emit(embers, center + Vector3.new(0, 1, 0), 8)
	end
	table.insert(blasts, blast)
end

local function release(index: number)
	local blast = blasts[index]
	for _, spike in blast.Spikes do
		give(spikes, spike.Part)
	end
	for _, block in blast.Ring do
		give(blocks, block)
	end
	for _, rock in blast.Rocks do
		give(blocks, rock.Part)
	end
	blasts[index] = blasts[#blasts]
	blasts[#blasts] = nil
end

local function renderBlast(
	blast: Blast,
	now: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local age = now - blast.Start
	for _, spike in blast.Spikes do
		local layer = LAYERS[spike.Layer]
		local since = age - layer.Delay
		local grown = easeOut(since / GROW, 4)
		local left -- 1 = tam, 0 = söndü
		local fade = layer.Fade
		if fade then
			local from = if layer.Neon then GROW else SCORCH_UNTIL
			left = math.clamp(1 - (since - from) / fade, 0, 1) ^ 0.5
		else
			left = 1 - math.clamp((since - ERODE_AT) / ERODE, 0, 1) ^ 1.4
		end
		n += 1
		parts[n] = spike.Part
		if since < 0 or left <= 0.03 then
			cframes[n] = park
			continue
		end
		local size
		if spike.Flat then
			local reach = math.max(grown * left, 0.02)
			-- CFrame'in +Y'si ucu, +Z'si yerin normalidir.
			size = Vector3.new(spike.Width * reach, spike.Length * reach, FLAT_HEIGHT)
		else
			size = Vector3.new(
				spike.Width * left,
				spike.Length * math.max(grown, 0.02) * (0.72 + 0.28 * left),
				spike.Width * left
			)
		end
		-- Boy sadece değişince yazılır (yanık izi yerinde dururken yazılmaz).
		if (spike.Part.Size - size).Magnitude > 0.01 then
			spike.Part.Size = size
		end
		cframes[n] = spikeCFrame(blast.Center + Vector3.new(0, layer.Lift, 0), spike.Turn, size)
	end
	local ring = age / RING_TIME
	if ring < 1 then
		local wide = blast.Radius * easeOut(ring * 1.5, 3)
		n = drawRing(
			blast.Ring,
			blast.Center,
			math.max(wide, 0.5),
			1.6 * (1 - ring) + 0.05,
			1.2 * (1 - ring) + 0.1,
			parts,
			cframes,
			n
		)
	else
		for _, block in blast.Ring do
			n += 1
			parts[n] = block
			cframes[n] = park
		end
	end
	for _, rock in blast.Rocks do
		local height = 0.5 + rock.Up * age - GRAVITY / 2 * age * age
		n += 1
		parts[n] = rock.Part
		cframes[n] = if height < -1.5
			then park
			else CFrame.new(
				blast.Center
					+ Vector3.new(math.cos(rock.Angle), 0, math.sin(rock.Angle)) * (2 + rock.Out * age)
					+ Vector3.new(0, height, 0)
			) * CFrame.Angles(rock.Spin * age, rock.Angle, rock.Spin * age * 0.6)
	end
	return n
end

-- Parçaları ve yerlerini listelere ekler, yeni uzunluğu döner. park: görünmeyen parçanın yeri.
function BlastGodVFX.Render(now: number, parts: { BasePart }, cframes: { CFrame }, n: number, park: CFrame): number
	clock = now
	for part in parked do
		n += 1
		parts[n] = part
		cframes[n] = park
		parked[part] = nil
	end
	for index = #leaps, 1, -1 do
		local leap = leaps[index]
		if leap.Root.Parent == nil or BlastGodPose.IsOver(BlastGodPose.Time(now - leap.Start, castTime())) then
			finish(index)
		else
			n = renderLeap(leap, now, parts, cframes, n, park)
		end
	end
	for index = #blasts, 1, -1 do
		if now - blasts[index].Start >= blasts[index].Life then
			release(index)
		else
			n = renderBlast(blasts[index], now, parts, cframes, n, park)
		end
	end
	if flashUntil > 0 then
		n += 1
		parts[n] = flash
		if now < flashUntil then
			flash.Size = Vector3.one * flashSize * (1 + (now - flashStart) * 12)
			cframes[n] = CFrame.new(flashAt)
		else
			flashUntil = 0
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

function BlastGodVFX.Init(parent: Instance, park: CFrame)
	local folder = Instance.new("Folder")
	folder.Name = "BlastGodVFX"
	for _ = 1, SPIKES do
		table.insert(spikes.Free, newPart(folder, "CornerWedgePart", "Spike", park))
	end
	for _ = 1, BLOCKS do
		table.insert(blocks.Free, newPart(folder, "Part", "Block", park))
	end
	flash = newPart(folder, "Part", "Flash", park);
	(flash :: Part).Shape = Enum.PartType.Ball
	flash.Material, flash.Color = Enum.Material.Neon, WHITE

	for _, side in SIDES do
		for _, piece in { "BlastCuff", "BlastHand" } do
			local kind = piece .. side
			gloves[kind] = {}
			local template = ModelTemplate.FromAssets("SoulWeapons", kind, "BlastGod")
			for _ = 1, if template then CASTERS else 0 do
				local copy, root = ModelTemplate.CloneWithRoot(template :: Instance)
				local model = copy :: Model
				local bars: { BasePart } = {}
				for _, child in model:GetChildren() do
					if child:IsA("BasePart") and string.match(child.Name, "^Bar%d$") then
						table.insert(bars, child)
					end
				end
				model:PivotTo(park)
				model.Parent = folder
				table.insert(gloves[kind], { Model = model, Root = root, Bars = bars, Scale = 1, Kind = kind })
			end
		end
	end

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
	RunService.PreSimulation:Connect(applyPoses)
end

return BlastGodVFX
