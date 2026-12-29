--!strict
-- Humanity's Strongest'ın Q görselleri (sadece istemci, hasar yok):
--   * Cast ("StrongestCast", Q'da bir kez, oyuncuya bağlı; yönü hedefe, Radius = hedefe uzaklık): karakter
--     Util/StrongestPose hareketini oynar. Ellerinde uzun düz kılıçlar (assets/SoulWeapons/TwinSaber), belinde teçhizat
--     (TwinGear) belirir; belden hedefe iki halat fırlar, uçarken gaz ve rüzgâr izi, dönerken kılıçların izi kalır.
--   * Slash ("SpinSlash", kesik başına bir kez): hedefin çevresinde her seferinde çaprazı değişen hilal kesik; sonuncusu
--     ("StrongestFinish") çift çapraz, halka ve parlama.
-- Parçalar Util/SoulVfxKit havuzundan gelir; yerlerini ProjectileRenderer'ın kare döngüsü taşır (Render).
local RunService = game:GetService("RunService")

local ModelTemplate = require(script.Parent.ModelTemplate)
local SkillPose = require(script.Parent.SkillPose)
local SoulVfxKit = require(script.Parent.SoulVfxKit)
local StrongestPose = require(script.Parent.StrongestPose)

type Prop = { Kind: string, Model: Model, Root: BasePart, Scale: number }
type Streak = { Part: BasePart, Side: number, Up: number, Lag: number }
type Cast = {
	UserId: number,
	Character: Model,
	Root: BasePart,
	Start: number,
	From: Vector3,
	Yaw: number, -- hedefin yönü
	Joints: SkillPose.Joints,
	Lower: number, -- bacakların poz ağırlığı (yürürken 0)
	Body: CFrame, -- belin köke göre dönüşü (iz buna göre döner)
	Props: { { Prop: Prop, Limb: BasePart, Grip: CFrame } },
	Target: Vector3,
	Waist: BasePart?,
	Hip: CFrame,
	Wires: { { Line: BasePart, Hook: BasePart } }, -- sağ, sol
	Gas: { { Part: BasePart, Size: number, At: Vector3? } },
	Streaks: { Streak },
	Trails: { { BasePart } }, -- sağ, sol
	Landed: boolean,
}
type Arc = { Parts: { BasePart }, Frame: CFrame, Radius: number, Width: number, Delay: number }
type Shard = { Part: BasePart, Way: Vector3, Length: number }
type Slash = {
	Ground: Vector3,
	Size: number, -- 4 studluk kesiğe göre
	Center: Vector3,
	Start: number,
	Arcs: { Arc },
	Shards: { Shard },
	Ring: { BasePart },
}

local WHITE, TEAL = Color3.fromRGB(240, 252, 255), Color3.fromRGB(92, 236, 220)
local STEEL, DEEP = Color3.fromRGB(176, 192, 204), Color3.fromRGB(30, 104, 112)

local CASTERS = 4 -- aynı anda kılıçla çizilen oyuncu
local PROPS: { [string]: number } = { TwinSaber = 2, TwinGear = 1 } -- oyuncu başına
-- Kılıç kolun uzantısında, ucu sağda öne, solda geriye yatık.
local GRIPS: { [string]: CFrame } =
	{ Right = CFrame.Angles(math.rad(-145), 0, 0), Left = CFrame.Angles(math.rad(145), 0, 0) }
local R6_HAND, R6_WAIST = CFrame.new(0, -1.02, 0), CFrame.new(0, -0.8, 0)
local WIRE, WIRE_THICK = Color3.fromRGB(52, 58, 66), 0.09
local GAS_COLOR, GAS_CLEAR = Color3.fromRGB(226, 236, 240), 0.35
-- Halatlar: fırlama süresi, bırakma anı, toplanma süresi (sn); beldeki çıkış ve hedefteki saplanma yeri (stud).
local WIRE_OUT, WIRE_HOLD, WIRE_BACK = 0.07, 0.27, 0.12
local WIRE_FROM, WIRE_TO = Vector3.new(1.12, 0.05, -0.7), Vector3.new(1.3, 1.6, 0)
local GAS, GAS_EVERY, GAS_TIME = 15, 0.017, 0.3 -- adet, sn, sn
local STREAKS = 6
local STREAK_CATCH = 0.2 -- sn; çizgilerin arkası bu kadar geriden yetişir
local TRAIL_PARTS, TRAIL_RADIUS, TRAIL_WIDTH, TRAIL_ARC = 11, 5.4, 1.4, 2.2 -- adet, stud, stud, rad
local TRAIL_THICK = 0.1 -- stud
local MIN_CUT, MAX_CUT = 4, 11 -- stud; kesiğin yarıçapı hedefin gövdesiyle büyür
local FINAL_SCALE = 1.35 -- son kesik
local ARC_PARTS, ARC_HALF = 12, 1.85 -- adet, rad
local SWEEP, ARC_TIME = 0.08, 0.22 -- sn: kesiğin ucunun varması, bütün ömrü
local ROLLS = { 0.6, -0.6, 0.2, -0.95 } -- rad; kesiklerin yatıklığı sırayla
local HEIGHT = 0.65 -- kesiğin yerden yüksekliği / yarıçap
local SHARDS, SHARD_TIME = 5, 0.2
local RING, RING_TIME = 20, 0.28
local SHAKE_CUT, SHAKE_FINAL, SHAKE_RANGE = 0.18, 0.55, 50 -- stud
local WALKING, LEG_BLEND = 1.5, 12 -- stud/sn, 1/sn

local StrongestVFX = {}

local props: { [string]: { Prop } } = {}
local casts: { Cast } = {}
local slashes: { Slash } = {}
local rollIndex = 0
local clock = 0
local pose: { [string]: CFrame } = {}
local random = Random.new()
local ease = SoulVfxKit.EaseOut

local function takeBlocks(count: number, color: Color3, neon: boolean): { BasePart }
	local blocks = {}
	for _ = 1, count do
		local part = SoulVfxKit.Take("Block", color, neon)
		if part then
			table.insert(blocks, part)
		end
	end
	return blocks
end

local function giveBlocks(blocks: { BasePart })
	for _, part in blocks do
		SoulVfxKit.Give("Block", part)
	end
end

local function parkAll(blocks: { BasePart }, parts: { BasePart }, cframes: { CFrame }, n: number, park: CFrame): number
	for _, part in blocks do
		n += 1
		parts[n] = part
		cframes[n] = park
	end
	return n
end

-- frame düzleminde yay (ön -Z, artı açı sağa), from'dan to'ya. tail: from ucu kalın, to ucu ince (iz); değilse iki uç ince.
local function drawArc(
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
		return parkAll(blocks, parts, cframes, n, park)
	end
	local long = math.abs(to - from) * radius / count * 1.12
	for k, part in blocks do
		local share = (k - 0.5) / count
		local taper = if tail then (1 - share) ^ 0.8 else math.sin(math.pi * share) ^ 0.7
		n += 1
		parts[n] = part
		SoulVfxKit.Fit(part, Vector3.new(long, TRAIL_THICK, math.max(width * taper, 0.05)))
		cframes[n] = frame * CFrame.Angles(0, -(from + (to - from) * share), 0) * CFrame.new(0, 0, -radius)
	end
	return n
end

-- Oyuncu --------------------------------------------------------------------------------------------
local function finish(index: number)
	local cast = casts[index]
	SkillPose.Restore(cast.Joints)
	for _, held in cast.Props do
		table.insert(props[held.Prop.Kind], held.Prop)
		SoulVfxKit.Park(held.Prop.Root)
	end
	for _, wire in cast.Wires do
		SoulVfxKit.Give("Block", wire.Line)
		SoulVfxKit.Give("Spike", wire.Hook)
	end
	for _, puff in cast.Gas do
		SoulVfxKit.Give("Ball", puff.Part)
	end
	for _, streak in cast.Streaks do
		SoulVfxKit.Give("Block", streak.Part)
	end
	for _, trail in cast.Trails do
		giveBlocks(trail)
	end
	table.remove(casts, index)
end

local function hold(cast: Cast, kind: string, limb: BasePart, grip: CFrame, scale: number)
	local prop = table.remove(props[kind])
	if prop == nil then
		return
	end
	SoulVfxKit.Unpark(prop.Root)
	if math.abs(prop.Scale - scale) > 0.02 then
		prop.Model:ScaleTo(scale)
		prop.Scale = scale
	end
	table.insert(cast.Props, { Prop = prop, Limb = limb, Grip = grip })
end

-- distance: hedefe uzaklık (halatlar oraya saplanır).
function StrongestVFX.Cast(now: number, userId: number, root: BasePart, yaw: number, distance: number)
	for index = #casts, 1, -1 do
		if casts[index].UserId == userId then
			finish(index)
		end
	end
	local character = root.Parent
	if character == nil or not character:IsA("Model") then
		return
	end
	local cast: Cast = {
		UserId = userId,
		Character = character,
		Root = root,
		Start = now,
		From = root.Position,
		Yaw = yaw,
		Joints = SkillPose.JointsOf(character),
		Lower = 1,
		Body = CFrame.identity,
		Props = {},
		Target = root.Position + CFrame.Angles(0, yaw, 0).LookVector * distance,
		Waist = nil,
		Hip = CFrame.identity,
		Wires = {},
		Gas = {},
		Streaks = {},
		Trails = { takeBlocks(TRAIL_PARTS, WHITE, true), takeBlocks(TRAIL_PARTS, TEAL, true) },
		Landed = false,
	}
	for side, grip in GRIPS do
		local hand, arm = character:FindFirstChild(side .. "Hand"), character:FindFirstChild(side .. " Arm")
		if hand and hand:IsA("BasePart") then
			hold(cast, "TwinSaber", hand, grip, math.clamp(root.Size.Y / 2, 0.7, 1.5))
		elseif arm and arm:IsA("BasePart") then
			hold(cast, "TwinSaber", arm, R6_HAND * grip, 1)
		end
	end
	local waist, torso = character:FindFirstChild("LowerTorso"), character:FindFirstChild("Torso")
	if waist and waist:IsA("BasePart") then
		cast.Waist = waist
		hold(cast, "TwinGear", waist, CFrame.identity, math.clamp(waist.Size.X / 2, 0.6, 1.5))
	elseif torso and torso:IsA("BasePart") then
		cast.Waist, cast.Hip = torso, R6_WAIST
		hold(cast, "TwinGear", torso, R6_WAIST, 1)
	end
	for _ = 1, 2 do
		local wire, hook = SoulVfxKit.Take("Block", WIRE, false), SoulVfxKit.Take("Spike", STEEL, false)
		if wire and hook then
			table.insert(cast.Wires, { Line = wire, Hook = hook })
		elseif wire then
			SoulVfxKit.Give("Block", wire)
		elseif hook then
			SoulVfxKit.Give("Spike", hook)
		end
	end
	for _ = 1, GAS do
		local part = SoulVfxKit.Take("Ball", GAS_COLOR, false)
		if part then
			part.Transparency = GAS_CLEAR
			table.insert(cast.Gas, { Part = part, Size = random:NextNumber(1.2, 2) })
		end
	end
	for k = 1, STREAKS do
		local part = SoulVfxKit.Take("Block", if k % 3 == 0 then TEAL else WHITE, true)
		if part then
			table.insert(cast.Streaks, {
				Part = part,
				Side = random:NextNumber(-1.8, 1.8),
				Up = random:NextNumber(-2.2, 2),
				Lag = random:NextNumber(0.6, 1.3),
			})
		end
	end
	SoulVfxKit.Dust(root.Position - Vector3.new(0, 2.5, 0), 6)
	table.insert(casts, cast)
end

-- Eklemler fizikten hemen önce yazılır: animasyonun o karedeki pozunun üstüne gelir.
local function applyPoses(dt: number)
	for _, cast in casts do
		local time = clock - cast.Start
		local weight = StrongestPose.Weight(time)
		local drop = StrongestPose.Sample(time, pose)
		-- Atılma karakteri çevirmez; gövde hedefe burada döner.
		local look = cast.Root.CFrame.LookVector
		pose.LowerTorso = CFrame.Angles(0, cast.Yaw - math.atan2(-look.X, -look.Z), 0) * pose.LowerTorso
		cast.Body = pose.LowerTorso
		local velocity = cast.Root.AssemblyLinearVelocity
		local walking = Vector3.new(velocity.X, 0, velocity.Z).Magnitude > WALKING
		local still = if walking and time > StrongestPose.Grounded then 0 else 1
		cast.Lower += (still - cast.Lower) * math.min(dt * LEG_BLEND, 1)
		local height = SkillPose.HeightScale(cast.Character, cast.Root)
		SkillPose.Write(cast.Joints, pose, drop * height, weight, weight * cast.Lower)
	end
end

local function renderCast(
	cast: Cast,
	now: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local time = now - cast.Start
	for _, held in cast.Props do
		n += 1
		parts[n] = held.Prop.Root
		cframes[n] = held.Limb.CFrame * held.Grip
	end

	-- Halatlar hedefe saplanır, oyuncuyu çeker, sonra toplanır.
	local waist = cast.Waist
	local reach = ease(time / WIRE_OUT, 1.5) * (1 - math.clamp((time - WIRE_HOLD) / WIRE_BACK, 0, 1))
	for index, wire in cast.Wires do
		local side = if index == 1 then 1 else -1
		parts[n + 1], parts[n + 2] = wire.Line, wire.Hook
		local from = if waist
			then (waist.CFrame * cast.Hip * CFrame.new(WIRE_FROM.X * side, WIRE_FROM.Y, WIRE_FROM.Z)).Position
			else cast.Root.Position
		local to = (
			CFrame.new(cast.Target)
			* CFrame.Angles(0, cast.Yaw, 0)
			* CFrame.new(WIRE_TO.X * side, WIRE_TO.Y, 0)
		).Position
		local way = to - from
		local length = way.Magnitude * reach
		if length < 0.5 then
			cframes[n + 1], cframes[n + 2] = park, park
		else
			-- -Z'si hedefe bakan dönüş.
			local turn = CFrame.Angles(0, math.atan2(-way.X, -way.Z), 0)
				* CFrame.Angles(math.asin(math.clamp(way.Unit.Y, -1, 1)), 0, 0)
			local line = CFrame.new(from) * turn
			SoulVfxKit.Fit(wire.Line, Vector3.new(WIRE_THICK, WIRE_THICK, length))
			cframes[n + 1] = line * CFrame.new(0, 0, -length / 2)
			local size = Vector3.new(0.3, 0.8, 0.3)
			wire.Hook.Size = size
			cframes[n + 2] = SoulVfxKit.SpikeCFrame(
				(line * CFrame.new(0, 0, -length)).Position,
				turn * CFrame.Angles(-math.pi / 2, 0, 0),
				size
			)
		end
		n += 2
	end

	-- Belin arkasından gaz: uçarken sırayla bırakılır, yerinde büyüyüp söner.
	for index, puff in cast.Gas do
		local born = index * GAS_EVERY
		n += 1
		parts[n] = puff.Part
		if puff.At == nil and time >= born then
			puff.At = cast.Root.Position
				- CFrame.Angles(0, cast.Yaw, 0).LookVector * 1.4
				+ Vector3.new(random:NextNumber(-0.5, 0.5), random:NextNumber(-0.6, 0.3), random:NextNumber(-0.5, 0.5))
		end
		local at, life = puff.At, (time - born) / GAS_TIME
		if at == nil or life >= 1 then
			cframes[n] = park
			continue
		end
		SoulVfxKit.Fit(puff.Part, Vector3.one * puff.Size * (0.5 + 1.1 * life) * (1 - life ^ 3))
		cframes[n] = CFrame.new(at + Vector3.new(0, 0.8 * life, 0))
	end

	-- Rüzgâr çizgileri: başlangıçtan oyuncuya uzanır, arkaları sonradan yetişir.
	local here = cast.Root.Position
	local path = here - cast.From
	local long = path.Magnitude
	for _, streak in cast.Streaks do
		n += 1
		parts[n] = streak.Part
		local back = ease((time - 0.04) / (0.25 + STREAK_CATCH * streak.Lag), 1.5)
		local length = long * (1 - back)
		if long < 1 or length < 0.4 then
			cframes[n] = park
			continue
		end
		local turn = CFrame.new(cast.From) * CFrame.Angles(0, math.atan2(-path.X, -path.Z), 0)
		SoulVfxKit.Fit(streak.Part, Vector3.new(0.1, 0.1, length))
		cframes[n] = turn * CFrame.new(streak.Side, streak.Up, -(long * back + length / 2))
	end

	-- Dönerken kılıçların izi.
	local spin = math.clamp((time - StrongestPose.SpinFrom) / 0.08, 0, 1)
		* math.clamp((StrongestPose.SpinTo - time) / 0.1, 0, 1)
	local frame = cast.Root.CFrame * CFrame.new(0, 1.8, 0) * cast.Body
	for index, trail in cast.Trails do
		if spin <= 0 then
			n = parkAll(trail, parts, cframes, n, park)
			continue
		end
		-- Sağ kılıç sağda, sol kılıç solda; iz dönüşün tersine uzar.
		local from = if index == 1 then 1.1 else 1.1 - math.pi
		n = drawArc(
			trail,
			frame,
			TRAIL_RADIUS,
			from,
			from + TRAIL_ARC * spin,
			TRAIL_WIDTH * spin,
			true,
			parts,
			cframes,
			n,
			park
		)
	end

	if not cast.Landed and time >= StrongestPose.Grounded then
		cast.Landed = true
		SoulVfxKit.Dust(here - Vector3.new(0, 2.5, 0), 5)
	end
	return n
end

-- Kesik ----------------------------------------------------------------------------------------------
-- ground: hedefin altındaki yer, yaw: kesenin baktığı yön.
function StrongestVFX.Slash(now: number, ground: Vector3, size: number, yaw: number, final: boolean)
	local cut = math.clamp(size, MIN_CUT, MAX_CUT)
	local radius = cut * (if final then FINAL_SCALE else 1)
	local center = ground + Vector3.new(0, cut * HEIGHT, 0)
	local slash: Slash =
		{ Ground = ground, Center = center, Start = now, Size = radius / MIN_CUT, Arcs = {}, Shards = {}, Ring = {} }
	local function add(roll: number, delay: number)
		local frame = CFrame.new(center)
			* CFrame.Angles(0, yaw + random:NextNumber(-0.3, 0.3), 0)
			* CFrame.Angles(0, 0, roll)
		-- Dışta koyu, ortada turkuaz, içte beyaz: simgedeki gibi kalın hilal.
		table.insert(slash.Arcs, {
			Parts = takeBlocks(ARC_PARTS, DEEP, false),
			Frame = frame * CFrame.new(0, -0.08, 0),
			Radius = radius * 1.06,
			Width = radius * 0.34,
			Delay = delay,
		})
		table.insert(slash.Arcs, {
			Parts = takeBlocks(ARC_PARTS, TEAL, true),
			Frame = frame,
			Radius = radius * 1.03,
			Width = radius * 0.24,
			Delay = delay,
		})
		table.insert(slash.Arcs, {
			Parts = takeBlocks(ARC_PARTS, WHITE, true),
			Frame = frame * CFrame.new(0, 0.05, 0),
			Radius = radius * 0.98,
			Width = radius * 0.13,
			Delay = delay,
		})
	end
	rollIndex = rollIndex % #ROLLS + 1
	if final then
		add(0.8, 0)
		add(-0.8, 0.03)
		slash.Ring = takeBlocks(RING, WHITE, true)
		SoulVfxKit.Flash(now, center + CFrame.Angles(0, yaw, 0).LookVector * -cut * 0.6, 2)
	else
		add(ROLLS[rollIndex], 0)
	end
	for k = 1, if final then SHARDS * 2 else SHARDS do
		local part = SoulVfxKit.Take("Spike", if k % 2 == 0 then STEEL else WHITE, true)
		if part then
			local angle = random:NextNumber(0, 6.28)
			table.insert(slash.Shards, {
				Part = part,
				Way = Vector3.new(math.cos(angle), random:NextNumber(-0.2, 0.9), math.sin(angle)).Unit,
				Length = random:NextNumber(1.6, 2.8) * radius / MIN_CUT,
			})
		end
	end
	SoulVfxKit.Shake(center, if final then SHAKE_FINAL else SHAKE_CUT, SHAKE_RANGE)
	table.insert(slashes, slash)
end

local function release(index: number)
	local slash = slashes[index]
	for _, arc in slash.Arcs do
		giveBlocks(arc.Parts)
	end
	for _, shard in slash.Shards do
		SoulVfxKit.Give("Spike", shard.Part)
	end
	giveBlocks(slash.Ring)
	slashes[index] = slashes[#slashes]
	slashes[#slashes] = nil
end

local function renderSlash(
	slash: Slash,
	now: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local age = now - slash.Start
	for _, arc in slash.Arcs do
		-- Uç hızla savrulur, arkası yetişip kesiği kapatır.
		local since = age - arc.Delay
		local head = ease(since / SWEEP, 2)
		local back = math.clamp((since - 0.06) / (ARC_TIME - 0.06), 0, 1) ^ 1.6
		n = drawArc(
			arc.Parts,
			arc.Frame,
			arc.Radius,
			ARC_HALF - 2 * ARC_HALF * back,
			ARC_HALF - 2 * ARC_HALF * head,
			arc.Width * (1 - 0.6 * back),
			false,
			parts,
			cframes,
			n,
			park
		)
	end
	local share = math.clamp(age / SHARD_TIME, 0, 1)
	for _, shard in slash.Shards do
		n += 1
		parts[n] = shard.Part
		if share >= 1 then
			cframes[n] = park
			continue
		end
		local size = Vector3.new(0.28 * (1 - share), shard.Length * (1 - 0.5 * share), 0.28 * (1 - share))
		SoulVfxKit.Fit(shard.Part, size)
		local at = slash.Center + shard.Way * slash.Size * (2 + 3.5 * ease(share, 2))
		-- +Y'si dışarı bakan dönüş.
		local turn = CFrame.lookAt(Vector3.zero, shard.Way).Rotation * CFrame.Angles(-math.pi / 2, 0, 0)
		cframes[n] = SoulVfxKit.SpikeCFrame(at, turn, size)
	end
	if #slash.Ring > 0 then
		local spread = math.clamp(age / RING_TIME, 0, 1)
		if spread >= 1 then
			return parkAll(slash.Ring, parts, cframes, n, park)
		end
		n = SoulVfxKit.DrawRing(
			slash.Ring,
			slash.Ground + Vector3.new(0, 0.1, 0),
			slash.Size * (1.5 + 4.5 * ease(spread, 2.5)),
			0.12,
			0.1 + 0.9 * (1 - spread),
			parts,
			cframes,
			n
		)
	end
	return n
end

-- Parçaları ve yerlerini listelere ekler, yeni uzunluğu döner. park: görünmeyen parçanın yeri.
function StrongestVFX.Render(now: number, parts: { BasePart }, cframes: { CFrame }, n: number, park: CFrame): number
	clock = now
	for index = #casts, 1, -1 do
		local cast = casts[index]
		local humanoid = cast.Character:FindFirstChildOfClass("Humanoid")
		local dead = humanoid ~= nil and humanoid.Health <= 0
		if cast.Root.Parent == nil or dead or StrongestPose.IsOver(now - cast.Start) then
			finish(index)
		else
			n = renderCast(cast, now, parts, cframes, n, park)
		end
	end
	for index = #slashes, 1, -1 do
		local slash = slashes[index]
		if now - slash.Start >= RING_TIME then
			release(index)
		else
			n = renderSlash(slash, now, parts, cframes, n, park)
		end
	end
	return n
end

function StrongestVFX.Init(parent: Instance, park: CFrame)
	for kind, each in PROPS do
		props[kind] = {}
		local template = ModelTemplate.FromAssets("SoulWeapons", kind, "HumanitysStrongest")
		for _ = 1, if template then CASTERS * each else 0 do
			local copy, root = ModelTemplate.CloneWithRoot(template :: Instance)
			local model = copy :: Model
			model:PivotTo(park)
			model.Parent = parent
			table.insert(props[kind], { Kind = kind, Model = model, Root = root, Scale = 1 })
		end
	end
	RunService.PreSimulation:Connect(applyPoses)
end

return StrongestVFX
