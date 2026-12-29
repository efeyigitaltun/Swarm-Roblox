--!strict
-- Half-Cold Half-Hot'un görselleri (sadece istemci, hasar yok):
--   * Cast ("HalfColdCast", Q'da bir kez, oyuncuya bağlı): karakter Util/HalfColdPose hareketini oynar; sol kolda buz, sağ
--     kolda ateş eldiveni belirir (assets/SoulWeapons/HalfFrost*, HalfEmber*), ateş çıkmadan önce sağ elde alev topu büyür.
--   * Ice ("IceBloom"): öndeki dilimde dışarı doğru yayılan buz sivrileri, düşmanların üstünde buz blokları. Beklerken
--     buzun altında yer çatlar, çatlaklardan kor görünür; ateş gelince buz kırılır, zemin plakaları havaya fırlar.
--   * Fire ("FireBloom", geniş olanı): çatlaklardan yelpaze gibi açılan yuvarlak alev sütunları, sonda büyük patlama.
--     Yanan düşmanın küçük alevi assets/Effects/FireBloom modelidir, onu ProjectileRenderer çizer.
-- Dilim: efektin konumu alanın ortası, yarıçapı menzilin yarısı, yönü oyuncunun baktığı yön; açısı Config'ten.
-- Parçalar Util/SoulVfxKit havuzundan gelir; yerlerini ProjectileRenderer'ın kare döngüsü taşır (Render).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local MobSyncController = require(script.Parent.Parent.Controllers.MobSyncController)
local HalfColdPose = require(script.Parent.HalfColdPose)
local ModelTemplate = require(script.Parent.ModelTemplate)
local SkillPose = require(script.Parent.SkillPose)
local SoulVfxKit = require(script.Parent.SoulVfxKit)

type Glove = { Model: Model, Root: BasePart, Scale: number, Kind: string }
type Cast = {
	UserId: number,
	Character: Model,
	Root: BasePart,
	Start: number,
	Joints: SkillPose.Joints,
	Lower: number, -- bacakların poz ağırlığı (yürürken 0)
	Gloves: { { Glove: Glove, Limb: BasePart, Offset: CFrame } },
	Fist: BasePart?, -- alevin çıktığı sağ el
	Palm: CFrame,
	Jets: { BasePart },
	Stomped: boolean,
	Thrown: boolean,
}
type Spike = { Part: BasePart, At: Vector3, Turn: CFrame, Length: number, Width: number, Delay: number }
type Cube = { Part: BasePart, At: CFrame, Size: Vector3, Delay: number }
type Shard = { Part: BasePart, At: Vector3, Way: Vector3, Up: number, Spin: number, Delay: number }
type Crack = { Part: BasePart, At: CFrame, Length: number, Width: number, Delay: number }
type Slab = { Part: BasePart, At: Vector3, Turn: CFrame, Way: Vector3, Up: number, Spin: number, Delay: number }
type Geyser = { Parts: { BasePart }, At: Vector3, Height: number, Width: number, Delay: number, Phase: number }
type Puff = { Part: BasePart, Way: Vector3, Size: number }
type Field = {
	Hot: boolean,
	Origin: Vector3,
	Yaw: number,
	Range: number,
	Start: number,
	Hold: number,
	-- buz
	Spikes: { Spike },
	Cubes: { Cube },
	Shards: { Shard },
	Cracks: { Crack },
	Slabs: { Slab },
	Fan: SoulVfxKit.Sigil?,
	NextSpark: number,
	-- ateş
	Geysers: { Geyser },
	Puffs: { Puff },
	Ring: { BasePart },
	Finish: Vector3,
	Finished: boolean,
}

local FROST, PALE = Color3.fromRGB(150, 214, 240), Color3.fromRGB(224, 247, 255)
local GLOW, DEEP = Color3.fromRGB(110, 226, 255), Color3.fromRGB(84, 156, 206)
local RED, ORANGE = Color3.fromRGB(226, 52, 22), Color3.fromRGB(255, 116, 26)
local YELLOW, SOOT = Color3.fromRGB(255, 214, 92), Color3.fromRGB(58, 30, 26)
local BASALT = Color3.fromRGB(52, 40, 40)

local MIN_BIG = 6 -- stud; bundan geniş "FireBloom" Q'dur
local CASTERS = 4 -- aynı anda eldivenle çizilen oyuncu
local KINDS = { "HalfFrostCuff", "HalfFrostFist", "HalfEmberCuff", "HalfEmberFist" }
-- R6 kolunda önkol ve el parçası yoktur; eldiven kolun altına oturur.
local R6_CUFF, R6_HAND = CFrame.new(0, -0.35, 0), CFrame.new(0, -1.02, 0)
local PALM = CFrame.new(0, -0.35, 0) * CFrame.Angles(math.pi, 0, 0) -- +Y'si parmak ucuna
local JETS, JET = 5, 1.5 -- sağ eldeki alev topu: adet, stud
local WALKING, LEG_BLEND = 1.5, 8 -- stud/sn, 1/sn
local STOMP_UNTIL = 0.3 -- sn; ayak vuruşu yürürken de görünür

-- Buz sıraları: menzilin payı, sivri sayısı.
local ROWS = { { 0.16, 3 }, { 0.34, 5 }, { 0.53, 7 }, { 0.73, 10 }, { 0.93, 13 } }
local SPREAD_ICE, SPREAD_FIRE = 0.24, 0.24 -- sn; dalganın menzil sonuna varması
local GROW, SHATTER = 0.14, 0.12 -- sn
local ICE_FROM, ICE_TO = 2.4, 6.2 -- stud; sivrilerin boyu, uzakta daha uzun
local CUBES = 14 -- buz içindeki düşman; fazlası bloksuz
local CUBE = Vector3.new(3, 3.6, 3)
local CUBE_CLEAR = 0.4 -- saydamlık
local SHARDS, GRAVITY = 22, 80 -- adet, stud/sn²
local SHARD_TIME = 0.7 -- sn
-- Çatlaklar ve plakalar.
local CRACKS, CRACK_STEPS = 5, 7 -- ana çatlak ve parça sayısı; her birinden üç dal çıkar
local CRACK_WIDTH = 0.75 -- stud; ateş anında
local CRACK_COOL = 0.9 -- sn; ateşten sonra soğuma
local SLABS, SLAB_LIFT = 18, 0.5 -- adet, stud (beklerken kabarma)
local SPARK_EVERY = 0.16 -- sn; çatlaklardan kıvılcım
-- Alev sütunları: menzilin payı, açının payı, boy çarpanı. Yakından uzağa, yelpaze gibi açılır.
local GEYSERS = {
	{ 0.2, 0, 0.7 },
	{ 0.44, -0.5, 0.85 },
	{ 0.44, 0.5, 0.85 },
	{ 0.72, -0.78, 1 },
	{ 0.72, 0.78, 1 },
	{ 0.92, -0.32, 1.1 },
	{ 0.92, 0.32, 1.1 },
}
local GEYSER_BALLS = 9
local GEYSER_TIME, GEYSER_HEIGHT, GEYSER_WIDTH = 0.6, 9.5, 3.4 -- sn, stud, stud
local SWEEP = 0.12 -- sn; dilimin sağından soluna
local FLOW = 2.6 -- 1/sn; alevin sütunda yükselişi
local FINISH_AT, FINISH_DELAY, FINISH_TIME = 0.64, 0.24, 0.55 -- menzilin payı, sn, sn
local FINISH_BALLS, FINISH_REACH = 26, 8.5 -- adet, stud
local RING = 24
local FAN_FADE = 0.45 -- sn
local SHAKE_ICE, SHAKE_FIRE, SHAKE_RANGE = 0.4, 0.9, 65 -- stud

local HalfColdVFX = {}

local gloves: { [string]: { Glove } } = {}
local casts: { Cast } = {}
local fields: { Field } = {}
local clock = 0
local pose: { [string]: CFrame } = {}
local random = Random.new()
local ease = SoulVfxKit.EaseOut

local function skillValue(field: string, fallback: number): number
	local skill = Config.Souls["soul_half_cold_half_hot"].Skill
	return (skill and (skill :: any)[field]) or fallback
end

local function freezeTime(): number
	return math.max(skillValue("FreezeTime", 1.5), 0.6)
end

local function halfAngle(): number
	return math.rad(skillValue("Angle", 90) / 2)
end

function HalfColdVFX.IsField(name: string?, radius: number): boolean
	return name == "IceBloom" or (name == "FireBloom" and radius >= MIN_BIG)
end

-- Yerdeki çizgi: dilimin kenarı ve içeride dallanan damarlar (birim menzil; ön -Z, burada -Y).
local function drawFan(half: number): { SoulVfxKit.Stroke }
	local strokes: { SoulVfxKit.Stroke } = {}
	local function at(angle: number, reach: number): Vector2
		return Vector2.new(math.sin(angle), -math.cos(angle)) * reach
	end
	local function add(from: Vector2, to: Vector2, width: number, bright: boolean)
		table.insert(strokes, { From = from, To = to, Width = width, Spin = 1, Bright = bright })
	end
	for k = 0, 9 do
		add(at(half * (k / 5 - 1), 1), at(half * ((k + 1.03) / 5 - 1), 1), 0.02, false)
	end
	add(at(-half, 0.06), at(-half, 1), 0.02, false)
	add(at(half, 0.06), at(half, 1), 0.02, false)
	for k = -2, 2 do
		local angle = half * k * 0.36
		add(at(angle, 0.12), at(angle, 0.92), 0.012, true)
		for _, reach in { 0.42, 0.66 } do
			add(at(angle, reach), at(angle - 0.085, reach + 0.13), 0.01, true)
			add(at(angle, reach), at(angle + 0.085, reach + 0.13), 0.01, true)
		end
	end
	return strokes
end

-- Oyuncu --------------------------------------------------------------------------------------------
local function finish(index: number)
	local cast = casts[index]
	SkillPose.Restore(cast.Joints)
	for _, worn in cast.Gloves do
		table.insert(gloves[worn.Glove.Kind], worn.Glove)
		SoulVfxKit.Park(worn.Glove.Root)
	end
	for _, part in cast.Jets do
		SoulVfxKit.Give("Ball", part)
	end
	table.remove(casts, index)
end

local function wear(cast: Cast, kind: string, limb: BasePart, offset: CFrame, scale: number)
	local glove = table.remove(gloves[kind])
	if glove == nil then
		return
	end
	SoulVfxKit.Unpark(glove.Root)
	if math.abs(glove.Scale - scale) > 0.02 then
		glove.Model:ScaleTo(scale)
		glove.Scale = scale
	end
	table.insert(cast.Gloves, { Glove = glove, Limb = limb, Offset = offset })
end

function HalfColdVFX.Cast(now: number, userId: number, root: BasePart)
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
		Joints = SkillPose.JointsOf(character),
		Lower = 1,
		Gloves = {},
		Fist = nil,
		Palm = PALM,
		Jets = {},
		Stomped = false,
		Thrown = false,
	}
	for _, side in { "Left", "Right" } do
		local cuff = if side == "Left" then "HalfFrostCuff" else "HalfEmberCuff"
		local fist = if side == "Left" then "HalfFrostFist" else "HalfEmberFist"
		local arm, hand = character:FindFirstChild(side .. "LowerArm"), character:FindFirstChild(side .. "Hand")
		if arm and hand and arm:IsA("BasePart") and hand:IsA("BasePart") then
			local scale = math.clamp(arm.Size.Y / 1.05, 0.6, 1.6)
			wear(cast, cuff, arm, CFrame.identity, scale)
			wear(cast, fist, hand, CFrame.identity, scale)
			if side == "Right" then
				cast.Fist = hand
			end
		else
			local whole = character:FindFirstChild(side .. " Arm")
			if whole and whole:IsA("BasePart") then
				wear(cast, cuff, whole, R6_CUFF, 1)
				wear(cast, fist, whole, R6_HAND, 1)
				if side == "Right" then
					cast.Fist, cast.Palm = whole, R6_HAND * PALM
				end
			end
		end
	end
	for k = 1, JETS do
		local color = if k == 1 then RED elseif k == JETS then YELLOW else ORANGE
		local jet = SoulVfxKit.Take("Ball", color, true)
		if jet then
			table.insert(cast.Jets, jet)
		end
	end
	table.insert(casts, cast)
end

-- Eklemler fizikten hemen önce yazılır: animasyonun o karedeki pozunun üstüne gelir.
local function applyPoses(dt: number)
	for _, cast in casts do
		local time = HalfColdPose.Time(clock - cast.Start, freezeTime())
		local weight = HalfColdPose.Weight(time)
		local drop = HalfColdPose.Sample(time, pose)
		local velocity = cast.Root.AssemblyLinearVelocity
		local walking = Vector3.new(velocity.X, 0, velocity.Z).Magnitude > WALKING
		local still = if walking and time > STOMP_UNTIL then 0 else 1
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
	local time = HalfColdPose.Time(now - cast.Start, freezeTime())
	for _, worn in cast.Gloves do
		n += 1
		parts[n] = worn.Glove.Root
		cframes[n] = worn.Limb.CFrame * worn.Offset
	end
	-- Sağ eldeki alev topu: beklerken büyür, savurunca dağılır.
	local fist = cast.Fist
	local charge = math.clamp((time - HalfColdPose.Windup) / 0.6, 0, 1)
	local spent = math.clamp((time - HalfColdPose.Fire) / 0.2, 0, 1)
	local power = charge * (1 - spent)
	for k, jet in cast.Jets do
		n += 1
		parts[n] = jet
		if fist == nil or power < 0.08 then
			cframes[n] = park
			continue
		end
		-- Biri ortada, diğerleri çevresinde dolanır.
		local turn = now * 9 + k * 2.4
		local away = if k == 1 then 0 else 0.55 * power
		local size = JET * power * (if k == 1 then 1.25 else 0.7) * random:NextNumber(0.85, 1.15)
		jet.Size = Vector3.one * size
		cframes[n] = CFrame.new(
			(fist.CFrame * cast.Palm * CFrame.new(0, 0.3, 0)).Position
				+ Vector3.new(math.cos(turn), math.sin(turn * 0.7), math.sin(turn)) * away
		)
	end
	if fist and not cast.Thrown and time >= HalfColdPose.Fire then
		cast.Thrown = true
		SoulVfxKit.Embers(fist.Position, 10)
	end
	if not cast.Stomped and time >= HalfColdPose.Stomp then
		cast.Stomped = true
		SoulVfxKit.Shake(cast.Root.Position, SHAKE_ICE, SHAKE_RANGE)
	end
	return n
end

-- Alan -----------------------------------------------------------------------------------------------
local function newField(now: number, origin: Vector3, yaw: number, range: number, hot: boolean): Field
	return {
		Hot = hot,
		Origin = origin,
		Yaw = yaw,
		Range = range,
		Start = now,
		Hold = freezeTime(),
		Spikes = {},
		Cubes = {},
		Shards = {},
		Cracks = {},
		Slabs = {},
		Fan = nil,
		NextSpark = 0,
		Geysers = {},
		Puffs = {},
		Ring = {},
		Finish = origin,
		Finished = false,
	}
end

-- Buzun altında yayılan çatlaklar: kırık çizgiler, bekleme boyunca oyuncudan dışarı ilerler.
local function addCracks(field: Field, half: number)
	local function at(angle: number, reach: number): Vector3
		local way = CFrame.Angles(0, field.Yaw - angle, 0).LookVector
		return field.Origin + way * field.Range * reach + Vector3.new(0, 0.12, 0)
	end
	local function add(from: Vector3, to: Vector3, reach: number, width: number)
		local part = SoulVfxKit.Take("Block", if width > 0.7 then ORANGE else RED, true)
		if part then
			table.insert(field.Cracks, {
				Part = part,
				At = CFrame.new((from + to) / 2) * CFrame.Angles(0, math.atan2(from.X - to.X, from.Z - to.Z), 0),
				Length = (to - from).Magnitude + 0.2,
				Width = width,
				Delay = HalfColdPose.Stomp + 0.2 + reach * (field.Hold - HalfColdPose.Stomp - 0.4),
			})
		end
	end
	for k = 1, CRACKS do
		local middle = half * (2 * (k - 0.5) / CRACKS - 1) * 1.05
		local last, lastAngle = at(middle * 0.5, 0.05), middle
		for step = 1, CRACK_STEPS do
			local reach = 0.05 + 0.92 * step / CRACK_STEPS
			local angle = math.clamp(middle + random:NextNumber(-0.12, 0.12) / (0.4 + reach), -half, half)
			local point = at(angle, reach)
			add(last, point, reach, 1 - 0.35 * reach)
			if step % 2 == 0 then
				local side = if random:NextNumber() < 0.5 then -1 else 1
				local tip =
					at(math.clamp(lastAngle + side * 0.2 / (0.4 + reach), -half, half), math.min(reach + 0.08, 0.99))
				add(last, tip, reach, 0.5)
			end
			last, lastAngle = point, angle
		end
	end
end

local function addIce(field: Field, half: number)
	local origin, range, turn = field.Origin, field.Range, CFrame.Angles(0, field.Yaw, 0)
	-- Buz, ayak yere vurunca çıkar.
	local wait = HalfColdPose.Stomp - 0.06
	for _, row in ROWS do
		local count = row[2]
		for k = 1, count do
			local angle = half * (2 * (k - 0.5 + random:NextNumber(-0.3, 0.3)) / count - 1) * 0.96
			local reach = range * math.min(row[1] + random:NextNumber(-0.05, 0.05), 0.97)
			local way = turn * CFrame.Angles(0, -angle, 0)
			local color = if k % 4 == 0 then GLOW elseif k % 2 == 0 then FROST else PALE
			local part = SoulVfxKit.Take("Spike", color, k % 4 == 0)
			if part == nil then
				break
			end
			local tall = (ICE_FROM + (ICE_TO - ICE_FROM) * row[1]) * random:NextNumber(0.75, 1.15)
			table.insert(field.Spikes, {
				Part = part,
				At = origin + way.LookVector * reach,
				-- Dışarı yatık, kendi çevresinde rastgele dönük.
				Turn = way
					* CFrame.Angles(-random:NextNumber(0.2, 0.6), 0, 0)
					* CFrame.Angles(0, random:NextNumber(0, 6.28), 0),
				Length = tall,
				Width = tall * 0.3 + 0.4,
				Delay = wait + reach / range * SPREAD_ICE,
			})
		end
	end
	local minCos = math.cos(half)
	for _, mob in MobSyncController:GetMobs() do
		if #field.Cubes >= CUBES then
			break
		end
		local offset = Vector3.new(mob.Position.X - origin.X, 0, mob.Position.Z - origin.Z)
		local far = offset.Magnitude
		if not mob.Alive or Config.Bosses[mob.TypeId] or far > range then
			continue
		end
		if far > 1e-3 and offset.Unit:Dot(turn.LookVector) < minCos then
			continue
		end
		local part = SoulVfxKit.Take("Block", FROST, false)
		if part == nil then
			break
		end
		part.Transparency = CUBE_CLEAR
		table.insert(field.Cubes, {
			Part = part,
			At = CFrame.new(origin + offset)
				* CFrame.Angles(0, random:NextNumber(0, 6.28), random:NextNumber(-0.08, 0.08)),
			Size = CUBE * random:NextNumber(0.9, 1.1),
			Delay = wait + far / range * SPREAD_ICE,
		})
	end
	for k = 1, SHARDS + SLABS do
		local slab = k > SHARDS
		local part = SoulVfxKit.Take("Block", if slab then BASALT elseif k % 2 == 0 then PALE else DEEP, false)
		if part == nil then
			break
		end
		local angle = half * random:NextNumber(-0.9, 0.9)
		local share = random:NextNumber(0.2, 0.95)
		local way = (turn * CFrame.Angles(0, -angle, 0)).LookVector
		if slab then
			part.Size = Vector3.new(random:NextNumber(1.2, 2.4), 0.5, random:NextNumber(1, 1.9))
			table.insert(field.Slabs, {
				Part = part,
				At = origin + way * range * share,
				Turn = CFrame.Angles(
					random:NextNumber(-0.3, 0.3),
					random:NextNumber(0, 6.28),
					random:NextNumber(-0.3, 0.3)
				),
				Way = way * random:NextNumber(3, 10),
				Up = random:NextNumber(16, 30),
				Spin = random:NextNumber(4, 9),
				Delay = share * SPREAD_FIRE,
			})
		else
			part.Size = Vector3.new(0.3, random:NextNumber(0.6, 1.4), 0.3)
			table.insert(field.Shards, {
				Part = part,
				At = origin + way * range * share,
				Way = way * random:NextNumber(4, 14),
				Up = random:NextNumber(12, 24),
				Spin = random:NextNumber(6, 14),
				Delay = share * SPREAD_FIRE,
			})
		end
	end
	field.Fan = SoulVfxKit.TakeSigil(drawFan(half), FROST, GLOW)
	addCracks(field, half)
end

local function addFire(field: Field, half: number)
	local turn = CFrame.Angles(0, field.Yaw, 0)
	for _, spot in GEYSERS do
		local balls = {}
		for _ = 1, GEYSER_BALLS do
			local part = SoulVfxKit.Take("Ball", ORANGE, true)
			if part then
				table.insert(balls, part)
			end
		end
		table.insert(field.Geysers, {
			Parts = balls,
			At = field.Origin + (turn * CFrame.Angles(0, -half * spot[2], 0)).LookVector * field.Range * spot[1],
			Height = GEYSER_HEIGHT * spot[3],
			Width = GEYSER_WIDTH * spot[3],
			-- Kol sağdan sola savrulur; sağdaki sütunlar önce çıkar.
			Delay = spot[1] * SPREAD_FIRE + (1 - spot[2]) / 2 * SWEEP,
			Phase = random:NextNumber(0, 6.28),
		})
	end
	field.Finish = field.Origin + turn.LookVector * field.Range * FINISH_AT
	for k = 1, FINISH_BALLS do
		local color = if k % 4 == 0 then SOOT elseif k % 4 == 1 then YELLOW elseif k % 4 == 2 then ORANGE else RED
		local part = SoulVfxKit.Take("Ball", color, k % 4 ~= 0)
		if part == nil then
			break
		end
		-- Yarım küreye eşit dağılım (altın açı).
		local up = (k - 0.5) / FINISH_BALLS
		local flat, angle = math.sqrt(1 - up * up), k * 2.4
		table.insert(field.Puffs, {
			Part = part,
			Way = Vector3.new(math.cos(angle) * flat, up, math.sin(angle) * flat),
			Size = random:NextNumber(2.6, 4.4),
		})
	end
	for _ = 1, RING do
		local part = SoulVfxKit.Take("Block", YELLOW, true)
		if part then
			table.insert(field.Ring, part)
		end
	end
	SoulVfxKit.Shake(field.Origin, SHAKE_ICE, SHAKE_RANGE)
	SoulVfxKit.Embers(field.Origin + turn.LookVector * field.Range * 0.4 + Vector3.new(0, 2, 0), 16)
end

-- center: dilimin ortası (yerde), radius: menzilin yarısı, yaw: bakılan yön.
function HalfColdVFX.Field(now: number, name: string, center: Vector3, radius: number, yaw: number)
	local hot = name == "FireBloom"
	local origin = center - CFrame.Angles(0, yaw, 0).LookVector * radius
	local field = newField(now, origin, yaw, radius * 2, hot)
	if hot then
		addFire(field, halfAngle())
	else
		addIce(field, halfAngle())
	end
	table.insert(fields, field)
end

local function release(index: number)
	local field = fields[index]
	for _, spike in field.Spikes do
		SoulVfxKit.Give("Spike", spike.Part)
	end
	for _, cube in field.Cubes do
		SoulVfxKit.Give("Block", cube.Part)
	end
	for _, shard in field.Shards do
		SoulVfxKit.Give("Block", shard.Part)
	end
	for _, slab in field.Slabs do
		SoulVfxKit.Give("Block", slab.Part)
	end
	for _, crack in field.Cracks do
		SoulVfxKit.Give("Block", crack.Part)
	end
	if field.Fan then
		for _, part in field.Fan.Parts do
			SoulVfxKit.Give("Block", part)
		end
	end
	for _, geyser in field.Geysers do
		for _, part in geyser.Parts do
			SoulVfxKit.Give("Ball", part)
		end
	end
	for _, puff in field.Puffs do
		SoulVfxKit.Give("Ball", puff.Part)
	end
	for _, part in field.Ring do
		SoulVfxKit.Give("Block", part)
	end
	fields[index] = fields[#fields]
	fields[#fields] = nil
end

local function lifeOf(field: Field): number
	return if field.Hot
		then math.max(FINISH_DELAY + FINISH_TIME, SPREAD_FIRE + SWEEP + GEYSER_TIME)
		else field.Hold + CRACK_COOL
end

local function renderIce(
	field: Field,
	now: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local age, hold, range = now - field.Start, field.Hold, field.Range
	-- Ateş oraya varınca buz kırılır.
	local function left(delay: number): number
		return 1 - math.clamp((age - hold - delay + HalfColdPose.Stomp) / SHATTER, 0, 1)
	end
	for _, spike in field.Spikes do
		local since = age - spike.Delay
		local tall = 0
		if since > 0 then
			local pop = 0.15 * math.sin(math.pi * math.clamp(since / (GROW * 2), 0, 1))
			tall = (ease(since / GROW, 3) + pop) * left(spike.Delay)
		end
		n += 1
		parts[n] = spike.Part
		if tall < 0.04 then
			cframes[n] = park
			continue
		end
		local size = Vector3.new(spike.Width, spike.Length * tall, spike.Width)
		SoulVfxKit.Fit(spike.Part, size)
		cframes[n] = SoulVfxKit.SpikeCFrame(spike.At - Vector3.new(0, 0.15, 0), spike.Turn, size)
	end

	for _, cube in field.Cubes do
		local since = age - cube.Delay
		local share = ease(since / GROW, 3) * left(cube.Delay)
		n += 1
		parts[n] = cube.Part
		if since <= 0 or share < 0.05 then
			cframes[n] = park
			continue
		end
		local size = Vector3.new(cube.Size.X, cube.Size.Y * share, cube.Size.Z)
		SoulVfxKit.Fit(cube.Part, size)
		cframes[n] = cube.At * CFrame.new(0, size.Y / 2, 0)
	end

	for _, shard in field.Shards do
		local since = age - hold - shard.Delay
		local height = 1.2 + shard.Up * since - GRAVITY / 2 * since * since
		n += 1
		parts[n] = shard.Part
		cframes[n] = if since <= 0
				or since > SHARD_TIME
				or height < -1
			then park
			else CFrame.new(shard.At + shard.Way * since + Vector3.new(0, height, 0)) * CFrame.Angles(
				shard.Spin * since,
				shard.Spin,
				shard.Spin * since * 0.6
			)
	end

	-- Kor birikir: çatlaklar uzar, kalınlaşır, titrer; ateşten sonra soğuyup kapanır.
	local charge = math.clamp((age - HalfColdPose.Stomp) / (hold - HalfColdPose.Stomp), 0, 1)
	local cool = math.clamp((age - hold - 0.15) / (CRACK_COOL - 0.15), 0, 1)
	local heat = (0.3 + 0.7 * charge * charge) * (1 + 0.18 * charge * math.sin(now * 26)) * (1 - cool)
	for _, crack in field.Cracks do
		local share = ease((age - crack.Delay) / 0.12, 2)
		n += 1
		parts[n] = crack.Part
		if share <= 0 or heat < 0.04 then
			cframes[n] = park
			continue
		end
		SoulVfxKit.Fit(crack.Part, Vector3.new(CRACK_WIDTH * crack.Width * heat, 0.14, crack.Length * share))
		cframes[n] = crack.At * CFrame.new(0, 0, crack.Length * (1 - share) / 2)
	end
	if charge > 0.25 and age < hold and age >= field.NextSpark and #field.Cracks > 0 then
		field.NextSpark = age + SPARK_EVERY
		local reached = math.max(math.floor(#field.Cracks * charge), 1)
		SoulVfxKit.Embers(field.Cracks[random:NextInteger(1, reached)].At.Position, 3)
	end

	-- Plakalar beklerken kabarır ve titrer, ateşle havaya fırlar.
	local swell = math.clamp((charge - 0.35) / 0.65, 0, 1)
	for _, slab in field.Slabs do
		local since = age - hold - slab.Delay
		n += 1
		parts[n] = slab.Part
		if swell <= 0 then
			cframes[n] = park
		elseif since <= 0 then
			local height = SLAB_LIFT * swell - 0.3 + 0.07 * swell * math.sin(now * 40 + slab.Spin * 9)
			cframes[n] = CFrame.new(slab.At + Vector3.new(0, height, 0)) * slab.Turn
		else
			local height = SLAB_LIFT - 0.3 + slab.Up * since - GRAVITY / 2 * since * since
			cframes[n] = if height < -1
				then park
				else CFrame.new(slab.At + slab.Way * since + Vector3.new(0, height, 0)) * CFrame.Angles(
					slab.Spin * since,
					0,
					slab.Spin * since * 0.5
				) * slab.Turn
		end
	end

	if field.Fan then
		n = SoulVfxKit.DrawSigil(
			field.Fan,
			field.Origin + Vector3.new(0, 0.08, 0),
			range * ease((age - HalfColdPose.Stomp + 0.06) / SPREAD_ICE, 1.6),
			field.Yaw,
			1 - math.clamp((age - hold) / FAN_FADE, 0, 1),
			parts,
			cframes,
			n,
			park
		)
	end
	return n
end

local function renderFire(
	field: Field,
	now: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local age = now - field.Start
	for _, geyser in field.Geysers do
		local life = (age - geyser.Delay) / GEYSER_TIME
		local count = #geyser.Parts
		-- Çabuk fışkırır, aşağıdan incelerek söner.
		local rise, fade = ease(life / 0.22, 2), math.clamp((1 - life) / 0.45, 0, 1)
		for k, part in geyser.Parts do
			n += 1
			parts[n] = part
			-- Her top sütunda durmadan yükselir; tepeye varınca dibe döner.
			local flow = (k / count + math.max(age - geyser.Delay, 0) * FLOW) % 1
			local size = geyser.Width * (1 - flow ^ 1.6 * 0.85) * rise * fade
			if life <= 0 or life >= 1 or size < 0.15 then
				cframes[n] = park
				continue
			end
			local color = if flow < 0.3 then YELLOW elseif flow < 0.65 then ORANGE else RED
			if part.Color ~= color then
				part.Color = color
			end
			SoulVfxKit.Fit(part, Vector3.one * size)
			local sway = flow * 1.3
			local swirl = geyser.Phase + flow * 7 + k * 2.1
			cframes[n] = CFrame.new(
				geyser.At
					+ Vector3.new(
						math.cos(swirl) * sway,
						geyser.Height * flow * rise + size * 0.25,
						math.sin(swirl) * sway
					)
			)
		end
	end

	local since = age - FINISH_DELAY
	local share = math.clamp(since / FINISH_TIME, 0, 1)
	if since >= 0 and not field.Finished then
		field.Finished = true
		SoulVfxKit.Flash(now, field.Finish + Vector3.new(0, 2, 0), 7)
		SoulVfxKit.Light(field.Finish + Vector3.new(0, 5, 0), 4)
		SoulVfxKit.Embers(field.Finish + Vector3.new(0, 2, 0), 30)
		SoulVfxKit.Dust(field.Finish + Vector3.new(0, 1, 0), 8)
		SoulVfxKit.Shake(field.Finish, SHAKE_FIRE, SHAKE_RANGE)
	end
	local active = since > 0 and share < 1
	for _, puff in field.Puffs do
		n += 1
		parts[n] = puff.Part
		if not active then
			cframes[n] = park
			continue
		end
		local size = puff.Size * math.sin(math.pi * math.clamp(0.12 + share * 0.88, 0, 1) ^ 0.7)
		SoulVfxKit.Fit(puff.Part, Vector3.one * math.max(size, 0.1))
		cframes[n] =
			CFrame.new(field.Finish + puff.Way * FINISH_REACH * ease(share, 3) + Vector3.new(0, 0.6 + 3 * share, 0))
	end
	if active then
		n = SoulVfxKit.DrawRing(
			field.Ring,
			field.Finish + Vector3.new(0, 0.1, 0),
			2 + field.Range * 0.42 * ease(share, 2.5),
			0.1 + 0.9 * (1 - share),
			0.1 + 1.3 * (1 - share),
			parts,
			cframes,
			n
		)
	else
		for _, part in field.Ring do
			n += 1
			parts[n] = part
			cframes[n] = park
		end
	end
	return n
end

-- Parçaları ve yerlerini listelere ekler, yeni uzunluğu döner. park: görünmeyen parçanın yeri.
function HalfColdVFX.Render(now: number, parts: { BasePart }, cframes: { CFrame }, n: number, park: CFrame): number
	clock = now
	for index = #casts, 1, -1 do
		local cast = casts[index]
		local humanoid = cast.Character:FindFirstChildOfClass("Humanoid")
		local dead = humanoid ~= nil and humanoid.Health <= 0
		local time = HalfColdPose.Time(now - cast.Start, freezeTime())
		if cast.Root.Parent == nil or dead or HalfColdPose.IsOver(time) then
			finish(index)
		else
			n = renderCast(cast, now, parts, cframes, n, park)
		end
	end
	for index = #fields, 1, -1 do
		local field = fields[index]
		if now - field.Start >= lifeOf(field) then
			release(index)
		else
			local draw = if field.Hot then renderFire else renderIce
			n = draw(field, now, parts, cframes, n, park)
		end
	end
	return n
end

function HalfColdVFX.Init(parent: Instance, park: CFrame)
	for _, kind in KINDS do
		gloves[kind] = {}
		local template = ModelTemplate.FromAssets("SoulWeapons", kind, "HalfColdHalfHot")
		for _ = 1, if template then CASTERS else 0 do
			local copy, root = ModelTemplate.CloneWithRoot(template :: Instance)
			local model = copy :: Model
			model:PivotTo(park)
			model.Parent = parent
			table.insert(gloves[kind], { Model = model, Root = root, Scale = 1, Kind = kind })
		end
	end
	RunService.PreSimulation:Connect(applyPoses)
end

return HalfColdVFX
