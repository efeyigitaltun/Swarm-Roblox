--!strict
-- Devil Child'ın görselleri (sadece istemci, hasar yok):
--   * Cast ("DevilChildCast", Q'da bir kez, oyuncuya bağlı): karakter Util/DevilChildPose hareketini oynar, iki omzunun
--     yanında aynı hareketi yapan mor hayalet eller belirir (Soul'un silahı).
--   * Bloom ("HandBloom"): yerden eller çıkar, parmakları kapanıp tutar, süre bitince açılıp batar. Q'da eller önce
--     alandaki düşmanların yanında, kalanı halka halka açar; pasifte düşman başına iki el. Her elin dibinde küçük bir sakura (assets/Effects/SakuraBloom),
--     Q'da zeminde alan kadar büyük bir sakura çizgisi (Osman).
-- Parçalar Util/SoulVfxKit havuzundan gelir; yerlerini ProjectileRenderer'ın kare döngüsü taşır (Render).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local MobSyncController = require(script.Parent.Parent.Controllers.MobSyncController)
local ModelTemplate = require(script.Parent.ModelTemplate)
local DevilChildPose = require(script.Parent.DevilChildPose)
local SkillPose = require(script.Parent.SkillPose)
local SoulVfxKit = require(script.Parent.SoulVfxKit)

type Blossom = { Model: Model, Root: BasePart }
type Hand = { Parts: { BasePart }, Scale: number, Side: number } -- Side: başparmağın yönü (1 / -1)
type Rooted = { Hand: Hand, Base: CFrame, Delay: number, Lean: number, Wrist: number, Phase: number, Blossom: Blossom? }
type Cast = {
	UserId: number,
	Character: Model,
	Root: BasePart,
	Start: number,
	Joints: SkillPose.Joints,
	Lower: number, -- bacakların poz ağırlığı (yürürken 0)
	Hands: { Hand },
}
type Petal = { Part: BasePart, Angle: number, Out: number, Up: number, Spin: number }
type Bloom = {
	Center: Vector3,
	Radius: number,
	Start: number,
	Hold: number,
	Hands: { Rooted },
	Ring: { BasePart },
	Flower: SoulVfxKit.Sigil?,
	Petals: { Petal },
}

local SKIN = Color3.fromRGB(244, 196, 200)
local VIOLET, GHOST = Color3.fromRGB(168, 72, 255), Color3.fromRGB(128, 62, 224)
local PINK, ROSE = Color3.fromRGB(255, 158, 196), Color3.fromRGB(236, 96, 158)
local BLOSSOM = Color3.fromRGB(255, 92, 164)

local MIN_BIG = 8 -- stud; bundan geniş alan Q'dur
local HANDS, MOB_HANDS = 18, 14 -- Q'daki el; en fazla bu kadarı düşman yanında
local PASSIVE_SCALE, MOB_SCALE = 0.72, 1.05
local REACH = 1.9 -- stud; elin tuttuğu düşmana uzaklığı (ölçek 1)
local HEIGHT = 6.2 -- stud; ölçek 1 elin boyu, bu kadar yerin altında başlar
-- Çiçek: halkanın yarıçapı (alanın payı), eldeki sayısı, ölçeği.
local RINGS = {
	{ At = 0.34, Count = 5, Scale = 1.3 },
	{ At = 0.62, Count = 6, Scale = 1.15 },
	{ At = 0.9, Count = 7, Scale = 1 },
}
local RISE, GRIP_AT, GRIP, SPREAD = 0.13, 0.14, 0.14, 0.1 -- sn: çıkış, kapanışın başı ve süresi, kenardaki ellerin gecikmesi
local LET_GO, SINK = 0.16, 0.34 -- sn: açılma, batma
local RING_PARTS, RING_TIME = 28, 0.3
local PETALS = 16
local BLOSSOMS = 26 -- ellerin dibindeki sakura havuzu
local BLOSSOM_LIFT = 0.05 -- stud
local FLOWER_AT, FLOWER_GROW, FLOWER_SPIN = 0.9, 0.35, 0.35 -- alanın payı, sn, rad/sn
local SHAKE_SIZE, SHAKE_RANGE = 0.45, 60 -- stud
local WALKING, LEG_BLEND = 1.5, 8 -- stud/sn, 1/sn

local GHOSTS = 0.62 -- hayalet ellerin ölçeği
local GHOST_CLEAR = 0.35 -- saydamlık
local GHOST_AT = Vector3.new(2.9, -1.1, 0.9) -- köke göre bileğin altı

-- El: ön kol, bilezik, avuç, başparmak, dört parmak ikişer boğum (ölçek 1). Avuç -Z'ye bakar.
local WRIST = 3
local PALM = Vector3.new(1.35, 1.3, 0.5)
local SIZES = {
	Vector3.new(0.92, 3.3, 0.78),
	Vector3.new(1.16, 0.3, 1.02),
	PALM,
	Vector3.new(0.34, 0.95, 0.34),
}
local FINGERS =
	{ { X = -0.5, Long = 0.66 }, { X = -0.17, Long = 0.8 }, { X = 0.17, Long = 0.76 }, { X = 0.5, Long = 0.56 } }
for _, finger in FINGERS do
	table.insert(SIZES, Vector3.new(0.3, finger.Long, 0.32))
	table.insert(SIZES, Vector3.new(0.27, finger.Long * 0.9, 0.28))
end

local DevilChildVFX = {}

local blossoms: { Blossom } = {}
local casts: { Cast } = {}
local blooms: { Bloom } = {}
local clock = 0
local pose: { [string]: CFrame } = {}
local random = Random.new()
local ease = SoulVfxKit.EaseOut

-- Zemindeki büyük sakura: ucu çentikli beş yaprağın çizgisi ve ortadaki tel uçları (birim çemberde).
local PETAL_OUTLINE = {
	Vector2.new(0.14, 0),
	Vector2.new(0.42, 0.22),
	Vector2.new(0.68, 0.32),
	Vector2.new(0.88, 0.27),
	Vector2.new(0.99, 0.12),
	Vector2.new(0.87, 0),
}
local function drawFlower(): { SoulVfxKit.Stroke }
	local strokes: { SoulVfxKit.Stroke } = {}
	local function add(from: Vector2, to: Vector2, turn: number, width: number, bright: boolean)
		local c, s = math.cos(turn), math.sin(turn)
		table.insert(strokes, {
			From = Vector2.new(from.X * c - from.Y * s, from.X * s + from.Y * c),
			To = Vector2.new(to.X * c - to.Y * s, to.X * s + to.Y * c),
			Width = width,
			Spin = 1,
			Bright = bright,
		})
	end
	for petal = 1, 5 do
		local turn = 2 * math.pi * petal / 5
		for k = 1, #PETAL_OUTLINE - 1 do
			local from, to = PETAL_OUTLINE[k], PETAL_OUTLINE[k + 1]
			add(from, to, turn, 0.024, false)
			add(Vector2.new(from.X, -from.Y), Vector2.new(to.X, -to.Y), turn, 0.024, false)
		end
		add(Vector2.new(0.16, 0), Vector2.new(0.46, 0), turn, 0.016, true)
	end
	return strokes
end
local FLOWER = drawFlower()

-- El ------------------------------------------------------------------------------------------------
local function giveHand(hand: Hand)
	for _, part in hand.Parts do
		SoulVfxKit.Give("Block", part)
	end
end

-- Havuzda yeterli parça yoksa nil (yarım el çizilmez).
local function takeHand(scale: number, side: number, ghost: boolean): Hand?
	local hand: Hand = { Parts = {}, Scale = scale, Side = side }
	for index, size in SIZES do
		local cuff = index == 2
		local color = if ghost then (if cuff then PINK else GHOST) elseif cuff then VIOLET else SKIN
		local part = SoulVfxKit.Take("Block", color, ghost or cuff)
		if part == nil then
			giveHand(hand)
			return nil
		end
		part.Size = size * scale
		part.Transparency = if ghost then GHOST_CLEAR else 0
		table.insert(hand.Parts, part)
	end
	return hand
end

-- base: bileğin altındaki dip; +Y ön kol yönü. wrist: avucun öne eğilmesi (rad), curl: 0 açık, 1 yumruk.
local function drawHand(
	hand: Hand,
	base: CFrame,
	wrist: number,
	curl: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number
): number
	local s = hand.Scale
	local palm = base * CFrame.new(0, WRIST * s, 0) * CFrame.Angles(-wrist, 0, 0)
	for index, part in hand.Parts do
		parts[n + index] = part
	end
	cframes[n + 1] = base * CFrame.new(0, 1.4 * s, 0)
	cframes[n + 2] = base * CFrame.new(0, 2.72 * s, 0)
	cframes[n + 3] = palm * CFrame.new(0, PALM.Y / 2 * s, 0)
	cframes[n + 4] = palm
		* CFrame.new(0.6 * hand.Side * s, 0.35 * s, -0.08 * s)
		* CFrame.Angles(-0.35 - 0.75 * curl, 0, (-0.95 + 0.6 * curl) * hand.Side)
		* CFrame.new(0, 0.42 * s, 0)
	local at = n + 4
	for index, finger in FINGERS do
		-- Açıkken parmaklar yelpaze gibi ayrılır.
		local fan = -finger.X * 0.42 * (1 - curl)
		local knuckle = palm
			* CFrame.new(finger.X * s, (PALM.Y - 0.06) * s, 0)
			* CFrame.Angles(-0.12 - 1.25 * curl - 0.05 * index * curl, 0, fan)
		local long = finger.Long * s
		cframes[at + 1] = knuckle * CFrame.new(0, long / 2, 0)
		cframes[at + 2] = knuckle
			* CFrame.new(0, long * 0.96, 0)
			* CFrame.Angles(-0.18 - 1.35 * curl, 0, 0)
			* CFrame.new(0, long * 0.43, 0)
		at += 2
	end
	return at
end

local function parkHand(hand: Hand, parts: { BasePart }, cframes: { CFrame }, n: number, park: CFrame): number
	for _, part in hand.Parts do
		n += 1
		parts[n] = part
		cframes[n] = park
	end
	return n
end

-- Oyuncu --------------------------------------------------------------------------------------------
local function holdTime(): number
	local skill = Config.Souls["soul_devil_child"].Skill
	return math.max(skill and skill.FreezeTime or 0, 0.6)
end

local function finish(index: number)
	local cast = casts[index]
	SkillPose.Restore(cast.Joints)
	for _, hand in cast.Hands do
		giveHand(hand)
	end
	table.remove(casts, index)
end

function DevilChildVFX.Cast(now: number, userId: number, root: BasePart)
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
		Lower = 0,
		Hands = {},
	}
	for _, side in { 1, -1 } do
		local hand = takeHand(GHOSTS, -side, true)
		if hand then
			table.insert(cast.Hands, hand)
		end
	end
	table.insert(casts, cast)
end

-- Eklemler fizikten hemen önce yazılır: animasyonun o karedeki pozunun üstüne gelir.
local function applyPoses(dt: number)
	for _, cast in casts do
		local time = DevilChildPose.Time(clock - cast.Start, holdTime())
		local weight = DevilChildPose.Weight(time)
		local drop = DevilChildPose.Sample(time, pose)
		local velocity = cast.Root.AssemblyLinearVelocity
		local still = if Vector3.new(velocity.X, 0, velocity.Z).Magnitude > WALKING then 0 else 1
		cast.Lower += (still - cast.Lower) * math.min(dt * LEG_BLEND, 1)
		local height = SkillPose.HeightScale(cast.Character, cast.Root)
		SkillPose.Write(cast.Joints, pose, drop * height, weight, weight * cast.Lower)
	end
end

-- Kapanma payı: çıkınca açık, sonra yumruk, bitince yeniden açık.
local function curlAt(age: number, hold: number): number
	return ease((age - GRIP_AT) / GRIP, 3) * (1 - ease((age - hold) / LET_GO, 2))
end

local function renderCast(
	cast: Cast,
	now: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local hold = holdTime()
	local age = now - cast.Start
	local curl = curlAt(age, hold)
	-- Belirme ve kaybolma: eller yerden yükselir gibi çıkar, bırakınca yukarı süzülerek söner.
	local shown = ease(age / 0.16, 3)
	local gone = math.clamp((age - hold - 0.1) / 0.3, 0, 1)
	for index, hand in cast.Hands do
		local side = if index == 1 then 1 else -1
		if gone >= 1 then
			n = parkHand(hand, parts, cframes, n, park)
			continue
		end
		if gone > 0 then
			for _, part in hand.Parts do
				part.Transparency = GHOST_CLEAR + (1 - GHOST_CLEAR) * gone
			end
		end
		local lift = -2.2 * (1 - shown) + 0.9 * (1 - curl) * shown + 1.4 * gone + 0.1 * math.sin(now * 5 + side)
		local base = cast.Root.CFrame
			* CFrame.new(GHOST_AT.X * side, GHOST_AT.Y + lift, GHOST_AT.Z - 1.2 * curl)
			* CFrame.Angles(-0.12 - 0.3 * curl, 0.35 * side * curl, -0.28 * side * (1 - curl * 0.6))
		n = drawHand(hand, base, 0.15 + 0.35 * curl, curl, parts, cframes, n)
	end
	return n
end

-- Yerden çıkan eller ----------------------------------------------------------------------------------
-- El at noktasında durur, avucu face noktasına bakar.
local function plant(
	bloom: Bloom,
	at: Vector3,
	face: Vector3,
	scale: number,
	lean: number,
	wrist: number,
	delay: number
)
	local hand = takeHand(scale, if random:NextNumber(0, 1) < 0.5 then 1 else -1, false)
	if hand == nil then
		return
	end
	local flat = Vector3.new(face.X, at.Y, face.Z)
	local base = if (flat - at).Magnitude > 0.05 then CFrame.lookAt(at, flat) else CFrame.new(at)
	local blossom = table.remove(blossoms)
	if blossom then
		SoulVfxKit.Unpark(blossom.Root)
	end
	table.insert(bloom.Hands, {
		Hand = hand,
		Base = base,
		Delay = delay,
		Lean = lean,
		Wrist = wrist,
		Phase = random:NextNumber(0, 6.28),
		Blossom = blossom,
	})
end

-- Q'da eller önce istemcinin bildiği mobların yanına çıkar.
function DevilChildVFX.Bloom(now: number, center: Vector3, radius: number)
	local soul = Config.Souls["soul_devil_child"]
	local big = radius >= MIN_BIG
	local bloom: Bloom = {
		Center = center,
		Radius = radius,
		Start = now,
		Hold = if big then holdTime() else math.max(soul.Passive and soul.Passive.HoldTime or 0, 0.4),
		Hands = {},
		Ring = {},
		Petals = {},
	}
	if big then
		local inside: { Vector3 } = {}
		for _, mob in MobSyncController:GetMobs() do
			local offset = mob.Position - center
			if mob.Alive and offset.X * offset.X + offset.Z * offset.Z <= radius * radius then
				table.insert(inside, Vector3.new(mob.Position.X, center.Y, mob.Position.Z))
			end
		end
		-- Kalabalıkta listeden eşit aralıkla seçilir.
		local count = math.min(#inside, MOB_HANDS)
		for k = 1, count do
			local mob = inside[math.floor((k - 1) * #inside / count) + 1]
			local out = mob - center
			local way = if out.Magnitude > 0.5 then out.Unit else Vector3.new(0, 0, -1)
			local delay = out.Magnitude / radius * SPREAD
			plant(bloom, mob + way * REACH * MOB_SCALE, mob, MOB_SCALE, 0.1, 0.95, delay)
		end
		local left = HANDS - count
		for index, ring in RINGS do
			-- Kalan eller halkalara paylaştırılır.
			local share = math.floor(ring.Count * left / HANDS + 0.5)
			for k = 1, share do
				local angle = 2 * math.pi * (k / share + index * 0.13)
				local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
				local at = center + out * radius * ring.At
				plant(bloom, at, center, ring.Scale, -0.3, 0.25, ring.At * SPREAD)
			end
		end
		bloom.Flower = SoulVfxKit.TakeSigil(FLOWER, BLOSSOM, PINK)
		for _ = 1, RING_PARTS do
			local part = SoulVfxKit.Take("Block", VIOLET, true)
			if part then
				table.insert(bloom.Ring, part)
			end
		end
		for k = 1, PETALS do
			local part = SoulVfxKit.Take("Block", if k % 3 == 0 then ROSE else PINK, false)
			if part then
				part.Size = Vector3.new(0.5, 0.06, 0.34)
				table.insert(bloom.Petals, {
					Part = part,
					Angle = 2 * math.pi * (k + random:NextNumber(-0.4, 0.4)) / PETALS,
					Out = radius * random:NextNumber(0.25, 0.95),
					Up = random:NextNumber(3, 7),
					Spin = random:NextNumber(2, 5),
				})
			end
		end
		SoulVfxKit.Dust(center + Vector3.new(0, 0.6, 0), 12)
		SoulVfxKit.Shake(center, SHAKE_SIZE, SHAKE_RANGE)
	else
		local turn = random:NextNumber(0, 2 * math.pi)
		for k = 0, 1 do
			local out = Vector3.new(math.cos(turn + math.pi * k), 0, math.sin(turn + math.pi * k))
			plant(bloom, center + out * REACH * PASSIVE_SCALE * 1.1, center, PASSIVE_SCALE, 0.08, 0.85, 0)
		end
	end
	table.insert(blooms, bloom)
end

local function release(index: number)
	local bloom = blooms[index]
	for _, rooted in bloom.Hands do
		giveHand(rooted.Hand)
		local blossom = rooted.Blossom
		if blossom then
			table.insert(blossoms, blossom)
			SoulVfxKit.Park(blossom.Root)
		end
	end
	for _, part in bloom.Ring do
		SoulVfxKit.Give("Block", part)
	end
	if bloom.Flower then
		for _, part in bloom.Flower.Parts do
			SoulVfxKit.Give("Block", part)
		end
	end
	for _, petal in bloom.Petals do
		SoulVfxKit.Give("Block", petal.Part)
	end
	blooms[index] = blooms[#blooms]
	blooms[#blooms] = nil
end

local function renderBloom(
	bloom: Bloom,
	now: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local age, hold = now - bloom.Start, bloom.Hold
	for _, rooted in bloom.Hands do
		local hand = rooted.Hand
		local since = age - rooted.Delay
		local sink = math.clamp((since - hold - LET_GO * 0.6) / SINK, 0, 1)
		local blossom = rooted.Blossom
		if blossom then
			-- El çıkarken yerden dönerek açılır, el batınca toprağa karışır.
			local open = ease(since / 0.25, 3)
			local at = rooted.Base.Position + Vector3.new(0, BLOSSOM_LIFT - 0.4 * (1 - open) - 0.4 * sink, 0)
			n += 1
			parts[n] = blossom.Root
			cframes[n] = if since <= 0 or sink >= 1
				then park
				else CFrame.new(at) * CFrame.Angles(0, rooted.Phase + 2.5 * open + 0.4 * age, 0)
		end
		if since <= 0 or sink >= 1 then
			n = parkHand(hand, parts, cframes, n, park)
			continue
		end
		local curl = curlAt(since, hold)
		-- Çıkarken biraz fazla uzar, sonra oturur; tutarken titrer.
		local up = ease(since / RISE, 3) + 0.12 * math.sin(math.pi * math.clamp(since / (RISE * 2), 0, 1))
		local depth = HEIGHT * hand.Scale * (up - 1 - sink * sink)
		local tremble = 0.035 * curl * math.sin(now * 38 + rooted.Phase)
		local sway = 0.05 * math.sin(now * 3 + rooted.Phase)
		local base = rooted.Base
			* CFrame.new(0, depth, 0)
			* CFrame.Angles(-(rooted.Lean + 0.1 * curl) + tremble, 0, sway + tremble)
		n = drawHand(hand, base, rooted.Wrist * (0.35 + 0.65 * curl), curl * 0.85, parts, cframes, n)
	end

	local flower = bloom.Flower
	if flower then
		n = SoulVfxKit.DrawSigil(
			flower,
			bloom.Center + Vector3.new(0, 0.1, 0),
			bloom.Radius * FLOWER_AT * ease(age / FLOWER_GROW, 3),
			age * FLOWER_SPIN,
			1 - math.clamp((age - hold) / 0.4, 0, 1),
			parts,
			cframes,
			n,
			park
		)
	end

	if #bloom.Ring > 0 then
		-- Halka vuruş alanının kenarına açılır, tutma boyunca ince çizgi olarak kalır.
		local spread = ease(age / RING_TIME, 3)
		local thin = 1 - math.clamp((age - hold) / 0.3, 0, 1)
		if thin > 0 then
			local burst = 1 - math.clamp(age / RING_TIME, 0, 1)
			n = SoulVfxKit.DrawRing(
				bloom.Ring,
				bloom.Center,
				math.max(bloom.Radius * spread, 0.5),
				0.08 + 1.1 * burst,
				(0.28 + 0.9 * burst) * thin,
				parts,
				cframes,
				n
			)
		else
			for _, part in bloom.Ring do
				SoulVfxKit.Give("Block", part)
			end
			table.clear(bloom.Ring)
		end
	end

	local length = hold + LET_GO + SINK
	for _, petal in bloom.Petals do
		local way = math.clamp(age / length, 0, 1)
		local angle = petal.Angle + way * 1.4
		local out = 1.5 + petal.Out * ease(way * 1.6, 2)
		local height = 0.3 + petal.Up * math.sin(math.pi * way ^ 0.7)
		n += 1
		parts[n] = petal.Part
		cframes[n] = CFrame.new(bloom.Center + Vector3.new(math.cos(angle) * out, height, math.sin(angle) * out))
			* CFrame.Angles(petal.Spin * age, petal.Angle, petal.Spin * age * 0.7)
	end
	return n
end

-- Parçaları ve yerlerini listelere ekler, yeni uzunluğu döner. park: görünmeyen parçanın yeri.
function DevilChildVFX.Render(now: number, parts: { BasePart }, cframes: { CFrame }, n: number, park: CFrame): number
	clock = now
	for index = #casts, 1, -1 do
		local cast = casts[index]
		local humanoid = cast.Character:FindFirstChildOfClass("Humanoid")
		local dead = humanoid ~= nil and humanoid.Health <= 0
		local time = DevilChildPose.Time(now - cast.Start, holdTime())
		if cast.Root.Parent == nil or dead or DevilChildPose.IsOver(time) then
			finish(index)
		else
			n = renderCast(cast, now, parts, cframes, n, park)
		end
	end
	for index = #blooms, 1, -1 do
		local bloom = blooms[index]
		if now - bloom.Start >= bloom.Hold + LET_GO + SINK + SPREAD then
			release(index)
		else
			n = renderBloom(bloom, now, parts, cframes, n, park)
		end
	end
	return n
end

function DevilChildVFX.Init(parent: Instance, park: CFrame)
	local template = ModelTemplate.FromAssets("Effects", "SakuraBloom", "DevilChild")
	for _ = 1, if template then BLOSSOMS else 0 do
		local copy, root = ModelTemplate.CloneWithRoot(template :: Instance)
		local model = copy :: Model
		model:PivotTo(park)
		model.Parent = parent
		table.insert(blossoms, { Model = model, Root = root })
	end
	RunService.PreSimulation:Connect(applyPoses)
end

return DevilChildVFX
