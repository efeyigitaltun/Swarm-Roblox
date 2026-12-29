--!strict
-- Crimson Archwizard'ın Q görselleri (sadece istemci, hasar yok):
--   * Chant ("ChantCircle", okurken tekrar eder): asa elde belirir, karakter Util/ArchwizardPose hareketini oynar, ayağının
--     altında büyü çemberi döner, korlar kristale toplanır. Yürürken bacaklar yürüme animasyonunda kalır.
--   * Explode ("CrimsonExplosion"): asanın ucundan ışın, yerde vuruş alanı kadar büyü çemberi, mantar biçimli patlama.
-- Parçalar Util/SoulVfxKit havuzundan gelir; yerlerini ProjectileRenderer'ın kare döngüsü taşır (Render).
-- Asa modeli: assets/SoulWeapons/ArchwizardStaff (kök tutma noktası, başı +Y).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local ArchwizardPose = require(script.Parent.ArchwizardPose)
local ModelTemplate = require(script.Parent.ModelTemplate)
local SkillPose = require(script.Parent.SkillPose)
local SoulVfxKit = require(script.Parent.SoulVfxKit)

type Staff = { Model: Model, Root: BasePart, Scale: number }
type Stroke = { From: Vector2, To: Vector2, Width: number, Spin: number, Bright: boolean } -- birim çemberde; Spin: dönüş yönü ve payı
type Sigil = { Strokes: { Stroke }, Parts: { BasePart } }
type Cast = {
	UserId: number,
	Character: Model,
	Root: BasePart,
	Start: number,
	Seen: number, -- son "ChantCircle"
	GroundY: number,
	Joints: SkillPose.Joints,
	Lower: number, -- bacakların poz ağırlığı (yürürken 0)
	Staff: Staff?,
	Limb: BasePart?,
	Grip: CFrame,
	Tip: Vector3,
	Sigil: Sigil,
	Orb: BasePart?,
	Shards: { BasePart },
	Motes: { BasePart },
	Ring: { BasePart },
	Planted: boolean,
	Released: boolean,
}
type Puff = { Part: BasePart, Kind: number, Angle: number, Roll: number, Size: number }
type Spike = { Part: BasePart, Turn: CFrame, Length: number, Width: number, Layer: number }
type Flame = { Part: BasePart, Angle: number, Height: number }
type Boom = {
	Center: Vector3,
	Scale: number, -- 40 studluk patlamaya göre
	Radius: number,
	Start: number,
	Sigil: Sigil,
	Puffs: { Puff },
	Spikes: { Spike },
	Flames: { Flame },
	Ring: { BasePart },
	Beam: BasePart?,
	From: Vector3,
}

local CRIMSON, DEEP = Color3.fromRGB(176, 26, 20), Color3.fromRGB(92, 20, 20)
local RED, ORANGE = Color3.fromRGB(255, 52, 34), Color3.fromRGB(255, 112, 24)
local YELLOW, SOOT = Color3.fromRGB(255, 198, 66), Color3.fromRGB(40, 16, 18)
local DUST = Color3.fromRGB(150, 110, 95)

local CASTERS = 4 -- aynı anda asayla çizilen oyuncu
local STAFF_TIP = 3.35 -- stud; kristalin tutma noktasına uzaklığı
local HAND_GRIP = CFrame.new(0, -0.05, 0)
local R6_GRIP = CFrame.new(0, -1, 0) -- R6 kolunda el parçası yoktur
local STAFF_OUT = 2.8 -- poz zamanı, sn; asa kaybolur
local LOST = 0.8 -- sn; okurken bu kadar "ChantCircle" gelmezse hareket iptal (oyuncu düştü)
local WALKING = 1.5 -- stud/sn; bundan hızlıysa bacaklar yürür
local LEG_BLEND = 8 -- 1/sn

local FOOT_RADIUS = 6 -- stud
local FOOT_SPIN, TARGET_SPIN = 0.9, 0.5 -- rad/sn
local MOTES, MOTE_REACH = 10, 7 -- adet, stud
local SHARDS = 3
local PLANT_RING, PLANT_TIME = 10, 0.35 -- parça, sn

local BASE_RADIUS = 40 -- stud; aşağıdaki ölçüler bu yarıçap için
local LIFE = 1.9 -- sn
local BEAM_TIME, BEAM_WIDTH = 0.16, 1.1 -- sn, stud
local SIGIL_GROW, SIGIL_UNTIL, SIGIL_FADE = 0.14, 0.95, 0.5 -- sn
local RING_COUNT, RING_TIME = 36, 0.4
local FLAMES, FLAME_TIME = 46, 0.6
local CLOUD_FADE_AT, CLOUD_FADE = 0.95, 0.9 -- sn
local SHAKE_SIZE, SHAKE_RANGE = 1.1, 110 -- stud
local SIDES_UP = 0.12 -- stud; çemberin yerden yüksekliği
local THICK = 0.08 -- stud

type Layer = {
	Color: Color3,
	Neon: boolean,
	Count: number,
	From: number,
	To: number,
	Width: number,
	Low: number,
	High: number,
	Until: number,
}
-- Patlamanın dibindeki alev dikenleri: boy ve genişlik (yarıçapın payı), yükselme açısı, sönmenin başlangıcı (sn).
local LAYERS: { Layer } = {
	{ Color = SOOT, Neon = false, Count = 14, From = 0.5, To = 0.72, Width = 0.09, Low = 14, High = 50, Until = 0.34 },
	{
		Color = CRIMSON,
		Neon = true,
		Count = 16,
		From = 0.42,
		To = 0.62,
		Width = 0.08,
		Low = 20,
		High = 62,
		Until = 0.3,
	},
	{
		Color = ORANGE,
		Neon = true,
		Count = 14,
		From = 0.3,
		To = 0.48,
		Width = 0.075,
		Low = 28,
		High = 70,
		Until = 0.24,
	},
}
local SPIKE_FADE = 0.45 -- sn
local CAP, TOP, STEM = 26, 8, 20 -- mantarın halkası, tepesi, gövdesi (top sayısı)

local ArchwizardVFX = {}

local staffs: { Staff } = {}
local casts: { Cast } = {}
local booms: { Boom } = {}
local clock = 0
local pose: { [string]: CFrame } = {}
local random = Random.new()
local ease = SoulVfxKit.EaseOut

-- Büyü çemberi ------------------------------------------------------------------------------------
-- Birim çemberde çizgiler: iki dış halka, altı köşeli yıldız, iç halka ve uydurma runeler.
local function drawPattern(segments: number, runes: number, width: number): { Stroke }
	local strokes: { Stroke } = {}
	local function at(turn: number, radius: number): Vector2
		return Vector2.new(math.cos(turn * 2 * math.pi), math.sin(turn * 2 * math.pi)) * radius
	end
	local function add(from: Vector2, to: Vector2, thick: number, spin: number, bright: boolean)
		table.insert(strokes, { From = from, To = to, Width = width * thick, Spin = spin, Bright = bright })
	end
	for k = 1, segments do
		add(at(k / segments, 1), at((k + 1.04) / segments, 1), 1.3, 1, false)
	end
	local inner = segments // 2
	for k = 1, inner do
		add(at(k / inner, 0.72), at((k + 1.04) / inner, 0.72), 0.8, 1, false)
	end
	for k = 1, 6 do
		add(at(k / 6, 0.72), at((k + 2) / 6, 0.72), 0.9, -1.6, true)
	end
	-- Rune: çapraz bir çizgi ve yanında kısa bir çentik.
	for k = 1, runes do
		local turn, lean = k / runes, if k % 2 == 0 then 0.012 else -0.012
		add(at(turn - lean, 0.79), at(turn + lean, 0.93), 0.9, 1, true)
		if k % 3 ~= 0 then
			add(at(turn + lean, 0.86), at(turn + lean + 0.018, if k % 2 == 0 then 0.9 else 0.82), 0.9, 1, true)
		end
	end
	return strokes
end
local FOOT_PATTERN = drawPattern(16, 9, 0.035)
local TARGET_PATTERN = drawPattern(36, 18, 0.022)

local function takeSigil(strokes: { Stroke }): Sigil
	local parts = {}
	for _, stroke in strokes do
		local part = SoulVfxKit.Take("Block", if stroke.Bright then ORANGE else RED, true)
		if part == nil then
			break
		end
		table.insert(parts, part)
	end
	return { Strokes = strokes, Parts = parts }
end

local function giveAll(kind: SoulVfxKit.Kind, list: { BasePart })
	for _, part in list do
		SoulVfxKit.Give(kind, part)
	end
	table.clear(list)
end

-- Boy sadece gözle görülür (%3) değişince yazılır.
local function fit(part: BasePart, size: Vector3)
	local old = part.Size
	local change = (old - size):Abs()
	if change.X > old.X * 0.03 or change.Y > old.Y * 0.03 or change.Z > old.Z * 0.03 then
		part.Size = size
	end
end

-- thin: çizgi kalınlığının payı (sönerken incelir).
local function renderSigil(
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
		fit(part, Vector3.new(along.Magnitude * radius, THICK, math.max(stroke.Width * radius * thin, 0.05)))
		cframes[n] = base
			* CFrame.Angles(0, spin * stroke.Spin, 0)
			* CFrame.new(middle.X, if stroke.Bright then 0.04 else 0, middle.Y)
			* CFrame.Angles(0, -math.atan2(along.Y, along.X), 0)
	end
	return n
end

-- Büyü okuma ----------------------------------------------------------------------------------------
local function castTime(): number
	local skill = Config.Souls["soul_crimson_archwizard"].Skill
	return math.max(skill and skill.CastTime or 0, 0.1)
end

local function dropStaff(cast: Cast)
	local staff = cast.Staff
	if staff then
		cast.Staff = nil
		table.insert(staffs, staff)
		SoulVfxKit.Park(staff.Root)
	end
end

local function dropCharge(cast: Cast)
	if cast.Orb then
		SoulVfxKit.Give("Ball", cast.Orb)
		cast.Orb = nil
	end
	giveAll("Block", cast.Shards)
	giveAll("Block", cast.Motes)
end

local function finish(index: number)
	local cast = casts[index]
	SkillPose.Restore(cast.Joints)
	dropStaff(cast)
	dropCharge(cast)
	giveAll("Block", cast.Sigil.Parts)
	giveAll("Block", cast.Ring)
	table.remove(casts, index)
end

-- groundY: oyuncunun altındaki zemin. Okurken her 0,3 sn'de bir gelir; ilki hareketi başlatır.
function ArchwizardVFX.Chant(now: number, userId: number, root: BasePart, groundY: number)
	for index = #casts, 1, -1 do
		local cast = casts[index]
		if cast.UserId == userId then
			if cast.Root == root and now - cast.Start < castTime() + 0.5 then
				cast.Seen, cast.GroundY = now, groundY
				return
			end
			finish(index)
		end
	end
	local character = root.Parent
	if character == nil or not character:IsA("Model") then
		return
	end
	local hand = character:FindFirstChild("RightHand")
	local limb = hand or character:FindFirstChild("Right Arm")
	local cast: Cast = {
		UserId = userId,
		Character = character,
		Root = root,
		Start = now,
		Seen = now,
		GroundY = groundY,
		Joints = SkillPose.JointsOf(character),
		Lower = 0,
		Staff = nil,
		Limb = if limb and limb:IsA("BasePart") then limb else nil,
		Grip = if hand then HAND_GRIP else R6_GRIP,
		Tip = root.Position + Vector3.new(0, 4, 0),
		Sigil = takeSigil(FOOT_PATTERN),
		Orb = SoulVfxKit.Take("Ball", RED, true),
		Shards = {},
		Motes = {},
		Ring = {},
		Planted = false,
		Released = false,
	}
	local staff = if cast.Limb then table.remove(staffs) else nil
	if staff then
		SoulVfxKit.Unpark(staff.Root)
		local arm = character:FindFirstChild("RightLowerArm")
		local scale = if arm and arm:IsA("BasePart") then math.clamp(arm.Size.Y / 1.05, 0.6, 1.6) else 1
		if math.abs(staff.Scale - scale) > 0.02 then
			staff.Model:ScaleTo(scale)
			staff.Scale = scale
		end
		cast.Staff = staff
	end
	local function fill(list: { BasePart }, count: number, color: Color3, neon: boolean, size: Vector3)
		for _ = 1, count do
			local part = SoulVfxKit.Take("Block", color, neon)
			if part then
				part.Size = size
				table.insert(list, part)
			end
		end
	end
	fill(cast.Shards, SHARDS, YELLOW, true, Vector3.new(0.22, 0.5, 0.22))
	fill(cast.Motes, MOTES, ORANGE, true, Vector3.one * 0.24)
	fill(cast.Ring, PLANT_RING, DUST, false, Vector3.one)
	table.insert(casts, cast)
end

-- Eklemler fizikten hemen önce yazılır: animasyonun o karedeki pozunun üstüne gelir.
local function applyPoses(dt: number)
	for _, cast in casts do
		local time = ArchwizardPose.Time(clock - cast.Start, castTime())
		local weight = ArchwizardPose.Weight(time)
		local drop = ArchwizardPose.Sample(time, pose)
		local velocity = cast.Root.AssemblyLinearVelocity
		local still = if Vector3.new(velocity.X, 0, velocity.Z).Magnitude > WALKING then 0 else 1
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
	local time = ArchwizardPose.Time(now - cast.Start, castTime())
	local at = cast.Root.Position
	local ground = Vector3.new(at.X, cast.GroundY + SIDES_UP, at.Z)

	local staff, limb = cast.Staff, cast.Limb
	if staff and limb then
		local _, turn = ArchwizardPose.Sample(time, pose)
		local held = limb.CFrame * cast.Grip * CFrame.Angles(math.rad(turn - 90), 0, 0)
		cast.Tip = (held * CFrame.new(0, STAFF_TIP * staff.Scale, 0)).Position
		if time >= STAFF_OUT then
			SoulVfxKit.Embers(cast.Tip, 8)
			dropStaff(cast)
		else
			n += 1
			parts[n] = staff.Root
			cframes[n] = held
		end
	end

	-- Asa yere değince çember açılır, büyü çıkınca kapanır.
	local since = time - ArchwizardPose.Planted
	local closing = math.clamp((time - ArchwizardPose.Cast) / 0.3, 0, 1)
	if closing >= 1 then
		giveAll("Block", cast.Sigil.Parts)
	end
	local radius = FOOT_RADIUS * ease(since / 0.25, 3) * (1 - closing * 0.4)
	n = renderSigil(cast.Sigil, ground, radius, now * FOOT_SPIN, 1 - closing, parts, cframes, n, park)
	if since >= 0 and not cast.Planted then
		cast.Planted = true
		SoulVfxKit.Dust(ground, 8)
		SoulVfxKit.Light(ground + Vector3.new(0, 3, 0), 1.4)
	end
	if since > 0 and since < PLANT_TIME then
		local share = since / PLANT_TIME
		n = SoulVfxKit.DrawRing(
			cast.Ring,
			ground,
			1 + 7 * ease(share, 3),
			0.4 * (1 - share) + 0.05,
			0.5,
			parts,
			cframes,
			n
		)
	elseif since >= PLANT_TIME then
		giveAll("Block", cast.Ring)
	else
		for _, part in cast.Ring do
			n += 1
			parts[n] = part
			cframes[n] = park
		end
	end

	if time >= ArchwizardPose.Cast then
		if not cast.Released then
			cast.Released = true
			dropCharge(cast)
			SoulVfxKit.Embers(cast.Tip, 14)
		end
		return n
	end
	-- Kristal dolar: top büyür, kıymıklar sırayla belirir, korlar kristale akar.
	local charge = math.clamp((time - ArchwizardPose.Raised) / (ArchwizardPose.Cast - ArchwizardPose.Raised), 0, 1)
	local orb = cast.Orb
	if orb then
		n += 1
		parts[n] = orb
		if charge > 0 then
			fit(orb, Vector3.one * (0.5 + 1.1 * charge) * (1 + 0.1 * math.sin(now * 22)))
			cframes[n] = CFrame.new(cast.Tip)
		else
			cframes[n] = park
		end
	end
	for k, shard in cast.Shards do
		n += 1
		parts[n] = shard
		cframes[n] = if charge > (k - 1) / SHARDS
			then CFrame.new(cast.Tip) * CFrame.Angles(0, now * (4 + 5 * charge) + 2 * math.pi * k / SHARDS, 0) * CFrame.new(
				1.7,
				0,
				0
			) * CFrame.Angles(0, math.pi / 4, 0)
			else park
	end
	for k, mote in cast.Motes do
		n += 1
		parts[n] = mote
		if since <= 0 then
			cframes[n] = park
			continue
		end
		local way = (since * (0.9 + 0.8 * charge) + k / MOTES) % 1
		local angle = k * 2.4 + way * 3
		local from = ground
			+ Vector3.new(math.cos(angle), 0.02, math.sin(angle)) * MOTE_REACH * (0.5 + 0.5 * (k % 3) / 2)
		cframes[n] = CFrame.new(from:Lerp(cast.Tip, way ^ 1.6)) * CFrame.Angles(way * 9, angle, 0)
	end
	return n
end

-- Patlama -------------------------------------------------------------------------------------------
-- Büyüsü tam şimdi biten en yakın büyücünün asası; yoksa ışın çizilmez.
local function casterTip(now: number, center: Vector3): Vector3?
	local best: Vector3?
	local bestScore = math.huge
	for _, cast in casts do
		local late = math.abs(now - cast.Start - castTime())
		local score = late * 100 + (cast.Tip - center).Magnitude
		if late < 0.5 and score < bestScore then
			best, bestScore = cast.Tip, score
		end
	end
	return best
end

function ArchwizardVFX.Explode(now: number, center: Vector3, radius: number)
	local scale = radius / BASE_RADIUS
	local from = casterTip(now, center)
	local boom: Boom = {
		Center = center,
		Scale = scale,
		Radius = radius,
		Start = now,
		Sigil = takeSigil(TARGET_PATTERN),
		Puffs = {},
		Spikes = {},
		Flames = {},
		Ring = {},
		Beam = if from then SoulVfxKit.Take("Block", YELLOW, true) else nil,
		From = from or center,
	}
	local function puff(kind: number, color: Color3, neon: boolean, angle: number, low: number, high: number)
		local part = SoulVfxKit.Take("Ball", color, neon)
		if part then
			table.insert(boom.Puffs, {
				Part = part,
				Kind = kind,
				Angle = angle,
				Roll = random:NextNumber(0, 2 * math.pi),
				Size = random:NextNumber(low, high) * 2 * scale,
			})
		end
	end
	for k = 1, STEM do
		local hot = k % 4 ~= 0
		puff(3, if k % 2 == 0 then YELLOW elseif hot then ORANGE else CRIMSON, hot, random:NextNumber(0, 6.28), 3, 4.6)
	end
	for k = 1, CAP do
		local hot = k % 4 == 0
		local color = if hot then ORANGE elseif k % 4 == 2 then DEEP else CRIMSON
		puff(1, color, hot, k * 2.4, 5.2, if hot then 6.2 else 7.8)
	end
	for k = 1, TOP do
		puff(2, if k % 3 == 0 then DEEP else CRIMSON, false, 2 * math.pi * k / TOP, 6, 8)
	end
	for index, layer in LAYERS do
		for k = 1, layer.Count do
			local part = SoulVfxKit.Take("Spike", layer.Color, layer.Neon)
			if part == nil then
				break
			end
			local yaw = 2 * math.pi * (k + random:NextNumber(-0.35, 0.35)) / layer.Count
			local rise = math.rad(random:NextNumber(layer.Low, layer.High))
			table.insert(boom.Spikes, {
				Part = part,
				Turn = CFrame.Angles(0, yaw, 0) * CFrame.Angles(math.pi / 2 - rise, 0, 0),
				Length = radius * random:NextNumber(layer.From, layer.To),
				Width = radius * layer.Width * random:NextNumber(0.75, 1.2),
				Layer = index,
			})
		end
	end
	for k = 1, FLAMES do
		local part =
			SoulVfxKit.Take("Spike", if k % 3 == 0 then YELLOW elseif k % 3 == 1 then CRIMSON else ORANGE, true)
		if part then
			table.insert(boom.Flames, {
				Part = part,
				Angle = 2 * math.pi * (k + random:NextNumber(-0.3, 0.3)) / FLAMES,
				Height = random:NextNumber(8, 16) * scale,
			})
		end
	end
	for _ = 1, RING_COUNT do
		local part = SoulVfxKit.Take("Block", YELLOW, true)
		if part then
			table.insert(boom.Ring, part)
		end
	end
	SoulVfxKit.Flash(now, center + Vector3.new(0, 3, 0), radius * 0.4)
	SoulVfxKit.Embers(center + Vector3.new(0, 4, 0), 50)
	SoulVfxKit.Dust(center + Vector3.new(0, 1, 0), 30)
	SoulVfxKit.Light(center + Vector3.new(0, 8, 0), 4)
	SoulVfxKit.Shake(center, SHAKE_SIZE, SHAKE_RANGE)
	table.insert(booms, boom)
end

local function release(index: number)
	local boom = booms[index]
	giveAll("Block", boom.Sigil.Parts)
	giveAll("Block", boom.Ring)
	for _, puff in boom.Puffs do
		SoulVfxKit.Give("Ball", puff.Part)
	end
	for _, spike in boom.Spikes do
		SoulVfxKit.Give("Spike", spike.Part)
	end
	for _, flame in boom.Flames do
		SoulVfxKit.Give("Spike", flame.Part)
	end
	if boom.Beam then
		SoulVfxKit.Give("Block", boom.Beam)
	end
	booms[index] = booms[#booms]
	booms[#booms] = nil
end

local function renderBoom(
	boom: Boom,
	now: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local age, center, scale = now - boom.Start, boom.Center, boom.Scale

	local beam = boom.Beam
	if beam then
		if age < BEAM_TIME then
			local target = center + Vector3.new(0, 2, 0)
			local width = BEAM_WIDTH * (1 - age / BEAM_TIME) + 0.05
			beam.Size = Vector3.new(width, width, math.max((target - boom.From).Magnitude, 0.1))
			n += 1
			parts[n] = beam
			cframes[n] = CFrame.lookAt(boom.From:Lerp(target, 0.5), target + Vector3.new(0.01, 0, 0))
		else
			SoulVfxKit.Give("Block", beam)
			boom.Beam = nil
		end
	end

	-- Çember vuruş alanının sınırını gösterir.
	n = renderSigil(
		boom.Sigil,
		center + Vector3.new(0, SIDES_UP, 0),
		boom.Radius * ease(age / SIGIL_GROW, 3),
		age * TARGET_SPIN,
		1 - math.clamp((age - SIGIL_UNTIL) / SIGIL_FADE, 0, 1),
		parts,
		cframes,
		n,
		park
	)

	-- Mantar bulutu: gövde yukarı akar, halka kendi içine kıvrılarak yükselir.
	local life = (1 - math.clamp((age - CLOUD_FADE_AT) / CLOUD_FADE, 0, 1)) ^ 0.8
	local stemLife = 1 - math.clamp((age - 0.7) / 0.6, 0, 1)
	local rise = (7 + 22 * ease(age / 1.15, 2.4)) * scale
	local wide = (4 + 9.5 * ease(age / 0.5, 3)) * scale
	local curl = 6 * ease(age / 0.45, 3) * scale
	for k, puff in boom.Puffs do
		local part, size, position = puff.Part, 0, center
		local out = Vector3.new(math.cos(puff.Angle), 0, math.sin(puff.Angle))
		if puff.Kind == 1 then
			local roll = puff.Roll - age * 5.2 / (1 + age * 0.7)
			size = puff.Size * ease(age / 0.22, 3) * life
			position = center
				+ out * (wide + curl * math.cos(roll))
				+ Vector3.new(0, rise + curl * 0.8 * math.sin(roll), 0)
		elseif puff.Kind == 2 then
			size = puff.Size * ease(age / 0.25, 3) * life
			position = center + out * 6 * scale + Vector3.new(0, rise + (3.5 + k % 3) * scale, 0)
		else
			local way = (k / STEM + age * 1.1) % 1
			local spread = (2.4 + 7 * (1 - way) ^ 3 + 1.6 * way) * scale
			local angle = puff.Angle + way * 3
			size = puff.Size * ease(age / 0.2, 3) * stemLife * (1.25 - 0.5 * way)
			position = center + Vector3.new(math.cos(angle) * spread, way * rise, math.sin(angle) * spread)
		end
		n += 1
		parts[n] = part
		if size < 0.15 then
			cframes[n] = park
			continue
		end
		fit(part, Vector3.one * size)
		cframes[n] = CFrame.new(position)
	end

	for _, spike in boom.Spikes do
		local layer = LAYERS[spike.Layer]
		local since = age - 0.02 * (spike.Layer - 1)
		local grown = ease(since / 0.15, 4)
		local left = 1 - math.clamp((since - layer.Until) / SPIKE_FADE, 0, 1) ^ 1.3
		n += 1
		parts[n] = spike.Part
		if since <= 0 or left <= 0.04 then
			cframes[n] = park
			continue
		end
		local size = Vector3.new(
			spike.Width * left,
			math.max(spike.Length * grown * (0.65 + 0.35 * left), 0.05),
			spike.Width * left
		)
		fit(spike.Part, size)
		cframes[n] = SoulVfxKit.SpikeCFrame(center, spike.Turn, size)
	end

	-- Alev duvarı ve şok halkası vuruş alanının kenarına kadar yayılır.
	local burn = (age - 0.03) / FLAME_TIME
	local reach = boom.Radius * (0.12 + 0.86 * ease(burn, 2.2))
	for k, flame in boom.Flames do
		n += 1
		parts[n] = flame.Part
		if burn <= 0 or burn >= 1 then
			cframes[n] = park
			continue
		end
		local tall = flame.Height
			* math.sin(math.pi * math.min(burn * 0.88 + 0.12, 1))
			* (1 + 0.2 * math.sin(age * 50 + k))
		local girth = 2 * math.pi * reach / FLAMES * 1.1
		local size = Vector3.new(math.min(girth, 3.4 * scale), math.max(tall, 0.05), 1.2 * scale)
		fit(flame.Part, size)
		local origin = center + Vector3.new(math.cos(flame.Angle), 0, math.sin(flame.Angle)) * reach
		cframes[n] = SoulVfxKit.SpikeCFrame(origin, CFrame.Angles(0, math.pi / 2 - flame.Angle, 0), size)
	end
	local ring = age / RING_TIME
	if ring < 1 then
		n = SoulVfxKit.DrawRing(
			boom.Ring,
			center,
			math.max(boom.Radius * ease(ring * 1.3, 3), 0.5),
			2.2 * (1 - ring) + 0.05,
			1.6 * (1 - ring) + 0.1,
			parts,
			cframes,
			n
		)
	else
		giveAll("Block", boom.Ring)
	end
	return n
end

-- Parçaları ve yerlerini listelere ekler, yeni uzunluğu döner. park: görünmeyen parçanın yeri.
function ArchwizardVFX.Render(now: number, parts: { BasePart }, cframes: { CFrame }, n: number, park: CFrame): number
	clock = now
	for index = #casts, 1, -1 do
		local cast = casts[index]
		local age = now - cast.Start
		local humanoid = cast.Character:FindFirstChildOfClass("Humanoid")
		local lost = age < castTime() and now - cast.Seen > LOST
		local dead = humanoid ~= nil and humanoid.Health <= 0
		if cast.Root.Parent == nil or lost or dead or ArchwizardPose.IsOver(ArchwizardPose.Time(age, castTime())) then
			finish(index)
		else
			n = renderCast(cast, now, parts, cframes, n, park)
		end
	end
	for index = #booms, 1, -1 do
		if now - booms[index].Start >= LIFE then
			release(index)
		else
			n = renderBoom(booms[index], now, parts, cframes, n, park)
		end
	end
	return n
end

function ArchwizardVFX.Init(parent: Instance, park: CFrame)
	local template = ModelTemplate.FromAssets("SoulWeapons", "ArchwizardStaff", "CrimsonArchwizard")
	for _ = 1, if template then CASTERS else 0 do
		local copy, root = ModelTemplate.CloneWithRoot(template :: Instance)
		local model = copy :: Model
		model:PivotTo(park)
		model.Parent = parent
		table.insert(staffs, { Model = model, Root = root, Scale = 1 })
	end
	RunService.PreSimulation:Connect(applyPoses)
end

return ArchwizardVFX
