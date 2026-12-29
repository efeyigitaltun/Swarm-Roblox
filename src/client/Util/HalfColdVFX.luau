--!strict
-- Half-Cold Half-Hot'un görselleri (sadece istemci, hasar yok):
--   * Cast ("HalfColdCast", Q'da bir kez, oyuncuya bağlı): karakter Util/HalfColdPose hareketini oynar; sol kolda buz, sağ
--     kolda ateş eldiveni belirir (assets/SoulWeapons/HalfFrost*, HalfEmber*), ateş atılmadan önce sağ elde alev büyür.
--   * Ice ("IceBloom"): öndeki dilimde dışarı doğru yayılan buz sivrileri, düşmanların üstünde buz blokları.
--   * Fire ("FireBloom", geniş olanı): aynı dilimden geçen alev dalgası. Yanan düşmanın küçük alevi assets/Effects/FireBloom
--     modelidir, onu ProjectileRenderer çizer.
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
type Spike = { Part: BasePart, At: Vector3, Turn: CFrame, Length: number, Width: number, Delay: number, Phase: number }
type Cube = { Part: BasePart, At: CFrame, Size: Vector3, Delay: number }
type Shard = { Part: BasePart, At: Vector3, Way: Vector3, Up: number, Spin: number, Delay: number }
type Field = {
	Hot: boolean,
	Origin: Vector3,
	Yaw: number,
	Range: number,
	Start: number,
	Hold: number,
	Spikes: { Spike },
	Cubes: { Cube },
	Shards: { Shard },
	Fan: SoulVfxKit.Sigil,
	Crest: { BasePart },
}

local FROST, PALE = Color3.fromRGB(150, 214, 240), Color3.fromRGB(224, 247, 255)
local GLOW, DEEP = Color3.fromRGB(110, 226, 255), Color3.fromRGB(84, 156, 206)
local RED, ORANGE = Color3.fromRGB(226, 52, 22), Color3.fromRGB(255, 116, 26)
local YELLOW = Color3.fromRGB(255, 204, 74)

local MIN_BIG = 6 -- stud; bundan geniş "FireBloom" Q'dur
local CASTERS = 4 -- aynı anda eldivenle çizilen oyuncu
local KINDS = { "HalfFrostCuff", "HalfFrostFist", "HalfEmberCuff", "HalfEmberFist" }
-- R6 kolunda önkol ve el parçası yoktur; eldiven kolun altına oturur.
local R6_CUFF, R6_HAND = CFrame.new(0, -0.35, 0), CFrame.new(0, -1.02, 0)
local PALM = CFrame.new(0, -0.35, 0) * CFrame.Angles(math.pi, 0, 0) -- +Y'si parmak ucuna
local JETS, JET = 4, 4.4 -- adet, stud
local WALKING, LEG_BLEND = 1.5, 8 -- stud/sn, 1/sn
local STOMP_UNTIL = 0.3 -- sn; ayak vuruşu yürürken de görünür

-- Dilimdeki sıralar: menzilin payı, buz ve alev sayısı.
local ROWS = {
	{ At = 0.16, Ice = 3, Fire = 4 },
	{ At = 0.34, Ice = 5, Fire = 6 },
	{ At = 0.53, Ice = 7, Fire = 9 },
	{ At = 0.73, Ice = 10, Fire = 12 },
	{ At = 0.93, Ice = 13, Fire = 15 },
}
local SPREAD_ICE, SPREAD_FIRE = 0.24, 0.3 -- sn; dalganın menzil sonuna varması
local GROW, SHATTER = 0.14, 0.12 -- sn
local ICE_FROM, ICE_TO = 2.4, 6.2 -- stud; sivrilerin boyu, uzakta daha uzun
local CUBES = 14 -- buz içindeki düşman; fazlası bloksuz
local CUBE = Vector3.new(3, 3.6, 3)
local CUBE_CLEAR = 0.4 -- saydamlık
local SHARDS, GRAVITY = 22, 80 -- adet, stud/sn²
local SHARD_TIME = 0.7 -- sn
local FLAME_TIME = 0.6 -- sn; bir alevin ömrü
local FLAME_FROM, FLAME_TO = 4, 8.5 -- stud
local CREST = 14 -- alev dalgasının önündeki yay
local FAN_FADE = 0.45 -- sn
local SHAKE_ICE, SHAKE_FIRE, SHAKE_RANGE = 0.4, 0.8, 65 -- stud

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
		SoulVfxKit.Give("Spike", part)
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
		local jet = SoulVfxKit.Take("Spike", color, true)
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
	-- Sağ eldeki alev: gerilirken büyür, savurunca uzar ve söner.
	local fist = cast.Fist
	local charge = math.clamp((time - HalfColdPose.Windup) / 0.35, 0, 1)
	local spent = math.clamp((time - HalfColdPose.Fire) / 0.22, 0, 1)
	local length = JET * charge * (1 - spent) * (if time > HalfColdPose.Fire - 0.08 then 1.6 else 1)
	for k, jet in cast.Jets do
		n += 1
		parts[n] = jet
		if fist == nil or length < 0.2 then
			cframes[n] = park
			continue
		end
		local share = 1 - 0.18 * (k - 1)
		local size = Vector3.new(1.3 * share, length * share * random:NextNumber(0.8, 1.15), 1.3 * share)
		jet.Size = size
		local palm = fist.CFrame * cast.Palm
		local turn = palm.Rotation
			* CFrame.Angles(random:NextNumber(-0.18, 0.18), random:NextNumber(0, 6.28), random:NextNumber(-0.18, 0.18))
		cframes[n] = SoulVfxKit.SpikeCFrame(palm.Position, turn, size)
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
-- center: dilimin ortası (yerde), radius: menzilin yarısı, yaw: bakılan yön.
function HalfColdVFX.Field(now: number, name: string, center: Vector3, radius: number, yaw: number)
	local hot = name == "FireBloom"
	local turn = CFrame.Angles(0, yaw, 0)
	local range, half = radius * 2, halfAngle()
	local origin = center - turn.LookVector * radius
	local field: Field = {
		Hot = hot,
		Origin = origin,
		Yaw = yaw,
		Range = range,
		Start = now,
		Hold = freezeTime(),
		Spikes = {},
		Cubes = {},
		Shards = {},
		Fan = SoulVfxKit.TakeSigil(drawFan(half), if hot then RED else FROST, if hot then YELLOW else GLOW),
		Crest = {},
	}
	local spread = if hot then SPREAD_FIRE else SPREAD_ICE
	-- Buz, ayak yere vurunca çıkar.
	local wait = if hot then 0 else HalfColdPose.Stomp - 0.06
	for _, row in ROWS do
		local count = if hot then row.Fire else row.Ice
		for k = 1, count do
			local angle = half * (2 * (k - 0.5 + random:NextNumber(-0.3, 0.3)) / count - 1) * 0.96
			local reach = range * math.min(row.At + random:NextNumber(-0.05, 0.05), 0.97)
			local way = turn * CFrame.Angles(0, -angle, 0)
			local color, neon = PALE, false
			if hot then
				color, neon = if k % 3 == 0 then YELLOW elseif k % 3 == 1 then RED else ORANGE, true
			elseif k % 4 == 0 then
				color, neon = GLOW, true
			elseif k % 2 == 0 then
				color = FROST
			end
			local part = SoulVfxKit.Take("Spike", color, neon)
			if part == nil then
				break
			end
			local low, high = if hot then FLAME_FROM else ICE_FROM, if hot then FLAME_TO else ICE_TO
			local tall = (low + (high - low) * row.At) * random:NextNumber(0.75, 1.15)
			local lean = random:NextNumber(0.2, 0.6) * (if hot then 0.7 else 1)
			table.insert(field.Spikes, {
				Part = part,
				At = origin + way.LookVector * reach,
				-- Dışarı yatık, kendi çevresinde rastgele dönük.
				Turn = way * CFrame.Angles(-lean, 0, 0) * CFrame.Angles(0, random:NextNumber(0, 6.28), 0),
				Length = tall,
				Width = tall * (if hot then 0.34 else 0.3) + 0.4,
				Delay = wait + reach / range * spread,
				Phase = random:NextNumber(0, 6.28),
			})
		end
	end
	if hot then
		for _ = 1, CREST do
			local part = SoulVfxKit.Take("Block", YELLOW, true)
			if part then
				table.insert(field.Crest, part)
			end
		end
		for _, share in { 0.35, 0.75 } do
			SoulVfxKit.Embers(origin + turn.LookVector * range * share + Vector3.new(0, 2, 0), 18)
		end
		SoulVfxKit.Light(center + Vector3.new(0, 5, 0), 3)
		SoulVfxKit.Shake(center, SHAKE_FIRE, SHAKE_RANGE)
	else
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
			local size = CUBE * random:NextNumber(0.9, 1.1)
			table.insert(field.Cubes, {
				Part = part,
				At = CFrame.new(origin + offset)
					* CFrame.Angles(0, random:NextNumber(0, 6.28), random:NextNumber(-0.08, 0.08)),
				Size = size,
				Delay = wait + far / range * spread,
			})
		end
		for k = 1, SHARDS do
			local part = SoulVfxKit.Take("Block", if k % 2 == 0 then PALE else DEEP, false)
			if part then
				part.Size = Vector3.new(0.3, random:NextNumber(0.6, 1.4), 0.3)
				local angle = half * random:NextNumber(-0.9, 0.9)
				local share = random:NextNumber(0.2, 0.95)
				local way = (turn * CFrame.Angles(0, -angle, 0)).LookVector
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
	for _, part in field.Fan.Parts do
		SoulVfxKit.Give("Block", part)
	end
	for _, part in field.Crest do
		SoulVfxKit.Give("Block", part)
	end
	fields[index] = fields[#fields]
	fields[#fields] = nil
end

local function lifeOf(field: Field): number
	return if field.Hot then SPREAD_FIRE + FLAME_TIME + 0.1 else field.Hold + SPREAD_FIRE + SHARD_TIME
end

local function renderField(
	field: Field,
	now: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local age, hold, range = now - field.Start, field.Hold, field.Range
	for _, spike in field.Spikes do
		local since = age - spike.Delay
		local tall, wide = 0, 1
		if field.Hot then
			local life = since / FLAME_TIME
			if life > 0 and life < 1 then
				tall = math.sin(math.pi * life ^ 0.6) * (1 + 0.16 * math.sin(now * 45 + spike.Phase))
				wide = 1 - 0.5 * life
			end
		elseif since > 0 then
			-- Alev dalgası oraya varınca buz kırılır.
			local broken = (age - hold - spike.Delay + HalfColdPose.Stomp) / SHATTER
			local pop = ease(since / GROW, 3) + 0.15 * math.sin(math.pi * math.clamp(since / (GROW * 2), 0, 1))
			tall = pop * (1 - math.clamp(broken, 0, 1))
		end
		n += 1
		parts[n] = spike.Part
		if tall < 0.04 then
			cframes[n] = park
			continue
		end
		local size = Vector3.new(spike.Width * wide, spike.Length * tall, spike.Width * wide)
		SoulVfxKit.Fit(spike.Part, size)
		cframes[n] = SoulVfxKit.SpikeCFrame(spike.At - Vector3.new(0, 0.15, 0), spike.Turn, size)
	end

	for _, cube in field.Cubes do
		local since = age - cube.Delay
		local left = 1 - math.clamp((age - hold - cube.Delay + HalfColdPose.Stomp) / SHATTER, 0, 1)
		local share = ease(since / GROW, 3) * left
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
		cframes[n] = if since <= 0 or height < -1
			then park
			else CFrame.new(shard.At + shard.Way * since + Vector3.new(0, height, 0)) * CFrame.Angles(
				shard.Spin * since,
				shard.Spin,
				shard.Spin * since * 0.6
			)
	end

	local wait = if field.Hot then 0 else HalfColdPose.Stomp - 0.06
	local last = if field.Hot then SPREAD_FIRE + 0.15 else hold
	n = SoulVfxKit.DrawSigil(
		field.Fan,
		field.Origin + Vector3.new(0, 0.1, 0),
		range * ease((age - wait) / (if field.Hot then SPREAD_FIRE else SPREAD_ICE), 1.6),
		field.Yaw,
		1 - math.clamp((age - last) / FAN_FADE, 0, 1),
		parts,
		cframes,
		n,
		park
	)

	if #field.Crest > 0 then
		local share = age / SPREAD_FIRE
		local reach = range * math.clamp(share, 0.05, 1)
		local half = halfAngle()
		local count = #field.Crest
		local size =
			Vector3.new(2 * half * reach / count * 1.1, 0.3 + 1.6 * math.sin(math.pi * math.min(share, 1)), 0.7)
		for k, part in field.Crest do
			n += 1
			parts[n] = part
			if share >= 1 then
				cframes[n] = park
				continue
			end
			part.Size = size
			cframes[n] = CFrame.new(field.Origin)
				* CFrame.Angles(0, field.Yaw + half * (2 * (k - 0.5) / count - 1), 0)
				* CFrame.new(0, size.Y / 2, -reach)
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
			n = renderField(field, now, parts, cframes, n, park)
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
