--!strict
-- Love Pillar'ın görselleri (sadece istemci, hasar yok):
--   * Dance ("LoveCast", Q'da bir kez, oyuncuya bağlı): dönerek savurma; kabzadan çıkan namlu kırbaç gibi uzayıp kıvrılır.
--   * Rush ("LoveRush", ultide bir kez, oyuncuya bağlı): namlu bedene sarılır, sonra birden açılır (kalp ve halkalar);
--     ulti boyunca bedenin çevresinde kurdele gibi süzülür, koşunca arkada dalgalanır.
--   * Whip ("WhipSpin", her savurmada, oyuncuya bağlı; Radius = vuruş alanı): fırça dokulu, katmanlı savurma izi, ışıltı tozu, ucunda yıldız.
-- Namlu her kare eğri boyunca dizilen dilimlerden çizilir. Hareket Util/LovePillarPose'da, kabza
-- assets/SoulWeapons/LoveHilt'te. Şekiller Util/SoulMesh, kıvılcımlar Util/SoulVfxKit havuzundan gelir.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local LovePillarPose = require(script.Parent.LovePillarPose)
local SkillPose = require(script.Parent.SkillPose)
local SoulMesh = require(script.Parent.SoulMesh)
local SoulVfxKit = require(script.Parent.SoulVfxKit)

type Cast = {
	UserId: number,
	Character: Model,
	Root: BasePart,
	Joints: SkillPose.Joints,
	Lower: number, -- bacakların poz ağırlığı (yürürken 0)
	Sword: SoulVfxKit.Prop?,
	Hand: BasePart?,
	Grip: CFrame,
	Move: LovePillarPose.Move,
	Start: number, -- hareketin başı
	Born: number, -- kılıcın belirdiği an
	Yaw: number,
	Linked: boolean,
	Blend: { [string]: CFrame }, -- önceki hareketin son pozu
	Lashes: number, -- bu harekette şimdiye kadar kaç savurma
	RushFrom: number?,
	RushUntil: number,
	Bloomed: boolean,
	NextHeart: number,
	Drift: Vector3, -- yumuşatılmış hız: süzülen namlu tersine yatar
	Seen: number,
	Reach: number, -- 0 bedene yakın, 1 savrulmuş
	Blades: { SoulMesh.Shot }, -- kabzadan uca dilimler
	Inks: { SoulMesh.Shot },
}
-- Bir savurmanın havada kalan izi.
type Lash = {
	Root: BasePart,
	Yaw: number, -- başının durduğu yön
	Tilt: CFrame,
	Height: number,
	Size: number,
	Sweep: number, -- bu kadar geriden başlar (radyan)
	Start: number,
	Time: number,
	Shots: { SoulMesh.Shot },
	Layers: { Layer }, -- Shots ile aynı sırada
}
type Petal = { At: Vector3, Fly: Vector3, Start: number, Size: number, Turn: number, Shot: SoulMesh.Shot }
-- Vuruşun ucunda parlayan ışık yıldızı: Face'e bakar, Spin kadar döner.
type Star = { At: Vector3, Face: CFrame, Start: number, Time: number, Size: number, Spin: number, Shot: SoulMesh.Shot }
type Pulse = { Root: BasePart, Yaw: number, Start: number, Shots: { SoulMesh.Shot } }

local DEEP, PINK, CREAM = Color3.fromRGB(232, 34, 118), Color3.fromRGB(255, 122, 182), Color3.fromRGB(255, 236, 246)
local STEEL, LINE = Color3.fromRGB(255, 226, 250), Color3.fromRGB(92, 6, 60)
-- Işık renkleri: akkor beyaz öz, macenta gövde, morumsu pembe parıltı.
local HOT, MAGENTA = Color3.fromRGB(255, 250, 255), Color3.fromRGB(255, 30, 160)
local HALO = Color3.fromRGB(255, 60, 200)

-- Bir katman. Clear: saydamlığı, Fade: ömrün bu payında sönmeye başlar, Lag: başın gerisinde kalışı (radyan),
-- Drift: sönerken dışa açılması.
type Layer = {
	Kind: SoulMesh.Kind,
	Color: Color3,
	Neon: boolean,
	Clear: number,
	Fade: number,
	Lag: number,
	Drift: number,
}
local function layer(
	kind: SoulMesh.Kind,
	color: Color3,
	neon: boolean,
	clear: number,
	fade: number,
	lag: number,
	drift: number
): Layer
	return { Kind = kind, Color = color, Neon = neon, Clear = clear, Fade = fade, Lag = lag, Drift = drift }
end
local LAYERS: { Layer } = {
	layer("LashGlow", HALO, true, 0.7, 0.4, 0, 0),
	layer("Lash", MAGENTA, true, 0, 0.45, 0, 0),
	layer("LashShine", HOT, true, 0, 0.6, 0, 0),
	layer("LashGrain", LINE, false, 0, 0.35, 0, 0),
	layer("LashWisp", Color3.fromRGB(255, 226, 160), true, 0, 0.5, 0.12, 0.07),
	layer("LashSpark", HOT, true, 0, 0.65, 0.2, 0.14),
	layer("LashGold", Color3.fromRGB(255, 226, 130), true, 0, 0.6, 0.3, 0.1),
}
local UP = Vector3.yAxis

local CASTERS, LASHES, PETALS, PULSES, STARS = 4, 14, 36, 3, 24 -- aynı anda en fazla; sonrası çizilmez
local GRIP = CFrame.Angles(math.rad(-140), 0, 0)
local R6_HAND = CFrame.new(0, -1.02, 0)
local SEGMENTS, HILT_LONG = 34, 1.2 -- namlunun dilimi, kabzadan namlunun çıktığı yer (stud)
local BLADE_WIDE, TIP_WIDE = 0.62, 0.16 -- stud
local SWORD_FADE = 0.15 -- sn; kılıcın belirmesi ve kaybolması
local LASH_TIME, LASH_SWEEP = 0.3, 0.09 -- sn: izin ömrü, savrulma
local PETAL_TIME, PULSE_TIME = 0.7, 0.5 -- sn
local HEART_EVERY = 0.3 -- sn; ultide koşarken arkada kalan kalpler
local BLEND = 0.05 -- sn; önceki hareketten geçiş
local WALKING, LEG_BLEND = 1.5, 14 -- stud/sn, 1/sn
local SHAKE_LASH, SHAKE_LAST, SHAKE_BLOOM, SHAKE_RANGE = 0.18, 0.7, 0.9, 60
local PUSH_LAST, PUSH_BLOOM = 0.9, 1.8 -- stud; kameranın öne atılması
-- Q'nun altı savurması: her biri başka eğimde ve yükseklikte. { öne eğim, yana eğim (derece), yükseklik (stud) }
local TILTS = { { 8, 10, -0.6 }, { -6, -14, 0.9 }, { 12, 6, 0.2 }, { -4, 17, 1.4 }, { 10, -12, 0.4 }, { -3, 4, -0.2 } }

local LovePillarVFX = {}

local swords: { SoulVfxKit.Prop } = {}
local casts: { Cast } = {}
local lashes: { Lash } = {}
local petals: { Petal } = {}
local pulses: { Pulse } = {}
local stars: { Star } = {}
local pose: { [string]: CFrame } = {}
local points: { Vector3 } = {}
local clock = 0
local random = Random.new()
local ease = SoulVfxKit.EaseOut

local function takeInto(list: { SoulMesh.Shot }, kind: SoulMesh.Kind, color: Color3, neon: boolean)
	local shot = SoulMesh.Take(kind, color, neon)
	if shot then
		table.insert(list, shot)
	end
end

local function rushTime(): number
	local ultimate = Config.Souls["soul_love_pillar"].Ultimate
	return if ultimate then ultimate.Duration or 0 else 0
end

-- Oyuncu --------------------------------------------------------------------------------------------
local function release(cast: Cast)
	SkillPose.Restore(cast.Joints)
	if cast.Sword then
		SoulVfxKit.GiveProp(swords, cast.Sword)
	end
	SoulMesh.GiveAll(cast.Blades)
	SoulMesh.GiveAll(cast.Inks)
end

local function castOf(now: number, userId: number, root: BasePart, yaw: number): Cast?
	for index, cast in casts do
		if cast.UserId == userId then
			if cast.Root == root then
				return cast
			end
			release(cast)
			table.remove(casts, index)
			break
		end
	end
	local character = root.Parent
	if character == nil or not character:IsA("Model") or #casts >= CASTERS then
		return nil
	end
	local cast: Cast = {
		UserId = userId,
		Character = character,
		Root = root,
		Joints = SkillPose.JointsOf(character),
		Lower = 1,
		Sword = nil,
		Hand = nil,
		Grip = GRIP,
		Move = "Dance",
		Start = -math.huge,
		Born = now,
		Yaw = yaw,
		Linked = false,
		Blend = {},
		Lashes = 0,
		RushFrom = nil,
		RushUntil = 0,
		Bloomed = true,
		NextHeart = now,
		Drift = Vector3.zero,
		Seen = now,
		Reach = 0,
		Blades = {},
		Inks = {},
	}
	local hand, arm = character:FindFirstChild("RightHand"), character:FindFirstChild("Right Arm")
	if hand and hand:IsA("BasePart") then
		cast.Hand = hand
		cast.Sword = SoulVfxKit.TakeProp(swords, math.clamp(root.Size.Y / 2, 0.7, 1.5))
	elseif arm and arm:IsA("BasePart") then
		cast.Hand, cast.Grip = arm, R6_HAND * GRIP
		cast.Sword = SoulVfxKit.TakeProp(swords, 1)
	end
	for k = 1, SEGMENTS do
		takeInto(cast.Blades, "Blade", if k % 2 == 0 then STEEL else HOT, true)
		takeInto(cast.Inks, "BladeInk", HALO, true)
	end
	table.insert(casts, cast)
	return cast
end

-- Yeni hareket: önceki sürüyorsa onun pozundan başlar.
local function start(cast: Cast, now: number, move: LovePillarPose.Move, yaw: number)
	cast.Linked = now - cast.Start < LovePillarPose.Time[cast.Move]
	if cast.Linked then
		LovePillarPose.Sample(now - cast.Start, cast.Move, cast.Blend)
	end
	cast.Move, cast.Start, cast.Yaw, cast.Lashes = move, now, yaw, 0
end

local function yawOf(root: BasePart): number
	local look = root.CFrame.LookVector
	return math.atan2(-look.X, -look.Z)
end

function LovePillarVFX.Dance(now: number, userId: number, root: BasePart, yaw: number)
	local cast = castOf(now, userId, root, yaw)
	if cast then
		start(cast, now, "Dance", yaw)
	end
end

function LovePillarVFX.Rush(now: number, userId: number, root: BasePart, yaw: number)
	local cast = castOf(now, userId, root, yaw)
	if cast then
		start(cast, now, "Rush", yaw)
		cast.RushFrom, cast.RushUntil, cast.Bloomed = now, now + rushTime(), false
	end
end

-- Savurma izi ve kalpler ------------------------------------------------------------------------------
local function petal(now: number, at: Vector3, fly: Vector3, size: number)
	if #petals >= PETALS then
		return
	end
	local shot = SoulMesh.Take("Heart", if random:NextNumber() < 0.5 then DEEP else PINK, true)
	if shot then
		table.insert(petals, {
			At = at,
			Fly = fly,
			Start = now,
			Size = size,
			Turn = random:NextNumber(0, 6.28),
			Shot = shot,
		})
	end
end

local function star(now: number, at: Vector3, face: CFrame, size: number, life: number, spin: number)
	local shot = if #stars < STARS then SoulMesh.Take("Twinkle", HOT, true) else nil
	if shot then
		table.insert(stars, { At = at, Face = face, Start = now, Time = life, Size = size, Spin = spin, Shot = shot })
	end
end

-- Savurmanın ucunda, kurdelenin üstünde art arda parlayan iki yıldız.
local function twinkle(now: number, center: Vector3, head: number, tilt: { number }, radius: number, rich: boolean)
	local plane = CFrame.new(center + UP * tilt[3]) * CFrame.Angles(math.rad(tilt[1]), 0, math.rad(tilt[2]))
	local camera = workspace.CurrentCamera
	local face = if camera then camera.CFrame.Rotation else CFrame.Angles(math.rad(-45), 0, 0)
	local first, second = head + 1.25, head + 0.5
	star(
		now + 0.05,
		plane * (Vector3.new(-math.sin(first), 0, -math.cos(first)) * radius * 0.93),
		face,
		if rich then 5 else 3,
		0.26,
		0.5
	)
	star(
		now + 0.1,
		plane * (Vector3.new(-math.sin(second), 0, -math.cos(second)) * radius * 0.99),
		face,
		if rich then 3 else 1.7,
		0.24,
		-0.6
	)
end

local function lash(
	now: number,
	root: BasePart,
	yaw: number,
	tilt: { number },
	size: number,
	sweep: number,
	life: number
)
	if #lashes >= LASHES then
		return
	end
	local new: Lash = {
		Root = root,
		Yaw = yaw,
		Tilt = CFrame.Angles(math.rad(tilt[1]), 0, math.rad(tilt[2])),
		Height = tilt[3],
		Size = size,
		Sweep = sweep,
		Start = now,
		Time = life,
		Shots = {},
		Layers = {},
	}
	for _, look in LAYERS do
		local shot = SoulMesh.Take(look.Kind, look.Color, look.Neon)
		if shot then
			table.insert(new.Shots, shot)
			table.insert(new.Layers, look)
		end
	end
	table.insert(lashes, new)
end

function LovePillarVFX.Whip(now: number, userId: number, root: BasePart, radius: number)
	local cast = castOf(now, userId, root, yawOf(root))
	if cast == nil then
		return
	end
	local dancing = cast.Move == "Dance" and now - cast.Start < LovePillarPose.Planted.Dance + 0.1
	if not dancing then
		start(cast, now, "Whip", yawOf(root))
	end
	cast.Lashes += 1
	local count = cast.Lashes
	local head = cast.Yaw + LovePillarPose.Turn(now - cast.Start + LASH_SWEEP, cast.Move)
	if dancing then
		local last = count >= #TILTS
		local tilt = TILTS[math.min(count, #TILTS)]
		local size = radius * (if last then 1.06 else 0.98)
		lash(now, root, head, tilt, size, 2, LASH_TIME)
		-- İç halka ters yönden gelir.
		lash(now, root, head + 2.6, tilt, size * 0.56, 2, LASH_TIME)
		twinkle(now, root.Position, head, tilt, size, last)
		SoulVfxKit.Shake(
			root.Position,
			if last then SHAKE_LAST else SHAKE_LASH,
			SHAKE_RANGE,
			if last then PUSH_LAST else 0
		)
		if last then
			SoulVfxKit.Dust(root.Position - UP * 2.8, 12)
		end
	else
		-- Ultide tek savurma: çapraz iki iz.
		lash(now + 0.08, root, cast.Yaw + 5.2, { 10, 14, 0.2 }, radius, 3, LASH_TIME + 0.08)
		lash(now + 0.13, root, cast.Yaw + 8.2, { -8, -12, 0.8 }, radius * 0.94, 3, LASH_TIME + 0.08)
		twinkle(now + 0.1, root.Position, cast.Yaw + 5.2, { 10, 14, 0.2 }, radius, true)
		SoulVfxKit.Shake(root.Position, SHAKE_LASH * 2, SHAKE_RANGE)
	end
	for k = 1, if dancing then 3 else 6 do
		local around = head - 0.5 * k
		local out = Vector3.new(-math.sin(around), 0, -math.cos(around))
		local away = radius * random:NextNumber(0.45, 0.95)
		petal(
			now + 0.02 * k,
			root.Position + out * away + UP * random:NextNumber(-1.5, 1),
			out * 5 + UP * random:NextNumber(3, 6),
			random:NextNumber(0.8, 1.3)
		)
	end
end

local function renderLash(
	shown: Lash,
	now: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local time = now - shown.Start
	local share = math.clamp(time / shown.Time, 0, 1)
	local swing = ease(time / LASH_SWEEP, 2)
	-- Baş ileri fırlar, iz sönerken hafifçe açılır.
	local plane = CFrame.new(shown.Root.Position + UP * shown.Height)
		* CFrame.Angles(0, shown.Yaw, 0)
		* shown.Tilt
		* CFrame.Angles(0, -shown.Sweep * (1 - swing) + 0.35 * share, 0)
	local size = shown.Size * (0.72 + 0.28 * swing + 0.04 * share)
	for k, shot in shown.Shots do
		local look = shown.Layers[k]
		local gone = math.clamp((share - look.Fade) / (1 - look.Fade), 0, 1)
		n += 1
		parts[n] = shot.Part
		if time <= 0 or gone >= 0.97 then
			cframes[n] = park
			continue
		end
		shot.Part.Transparency = look.Clear + (1 - look.Clear) * gone
		local wide = size * (1 + look.Drift * share)
		cframes[n] = SoulMesh.Place(
			shot,
			plane * CFrame.new(0, 8 * look.Drift * share, 0) * CFrame.Angles(0, -look.Lag * share, 0),
			Vector3.new(wide, size * (1 + 5 * look.Drift * share), wide)
		)
	end
	return n
end

local function renderPetal(
	shown: Petal,
	now: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local time = now - shown.Start
	local share = math.clamp(time / PETAL_TIME, 0, 1)
	-- Fırlar, yavaşlar, süzülürken küçülür.
	local size = shown.Size * math.min(share / 0.12, 1) * (1 - share ^ 2.5)
	n += 1
	parts[n] = shown.Shot.Part
	cframes[n] = if time <= 0 or size < 0.05
		then park
		else SoulMesh.Place(
			shown.Shot,
			CFrame.new(shown.At + shown.Fly * PETAL_TIME * 0.5 * ease(share, 2))
				* CFrame.Angles(0, shown.Turn + 3 * share, 0.35 * math.sin(time * 8 + shown.Turn)),
			Vector3.one * size
		)
	return n
end

-- Yıldız birden parlar, dönerken incelir.
local function renderStar(
	shown: Star,
	now: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local time = now - shown.Start
	local share = math.clamp(time / shown.Time, 0, 1)
	local size = shown.Size * math.sin(math.pi * share ^ 0.6)
	n += 1
	parts[n] = shown.Shot.Part
	cframes[n] = if time <= 0 or size < 0.05
		then park
		else SoulMesh.Place(
			shown.Shot,
			CFrame.new(shown.At) * shown.Face * CFrame.Angles(0, 0, shown.Spin * ease(share * 1.4, 2)),
			Vector3.one * size
		)
	return n
end

-- Ultinin açılışı: arkada büyüyen kalp (dış, öz).
local function renderPulse(shown: Pulse, now: number, parts: { BasePart }, cframes: { CFrame }, n: number): number
	local share = math.clamp((now - shown.Start) / PULSE_TIME, 0, 1)
	-- Yüreğin atışı gibi: hızla büyür, bir an durur, açılıp söner.
	local size = 7.5 * ease(share * 3.5, 3) * (1 + 0.5 * math.max(share - 0.45, 0) ^ 1.5)
	local base = CFrame.new(shown.Root.Position + UP * 1.2) * CFrame.Angles(0, shown.Yaw, 0)
	for k, shot in shown.Shots do
		n += 1
		parts[n] = shot.Part
		shot.Part.Transparency = math.clamp((share - 0.35 - 0.1 * k) / 0.45, 0, 1)
		local wide = size * (if k == 1 then 1 elseif k == 2 then 0.86 else 0.66)
		cframes[n] = SoulMesh.Place(
			shot,
			base * CFrame.new(0, 0, 2.6 - 0.25 * k),
			Vector3.new(wide, wide, math.max(size * 0.12, 0.1))
		)
	end
	return n
end

-- Eklemler fizikten hemen önce yazılır: animasyonun o karedeki pozunun üstüne gelir.
local function applyPoses(dt: number)
	for _, cast in casts do
		local time = clock - cast.Start
		if time >= LovePillarPose.Time[cast.Move] then
			SkillPose.Restore(cast.Joints)
			continue
		end
		local weight = LovePillarPose.Weight(time, cast.Move, cast.Linked)
		local drop = LovePillarPose.Sample(time, cast.Move, pose)
		if cast.Linked and time < BLEND then
			for name, from in cast.Blend do
				pose[name] = from:Lerp(pose[name], time / BLEND)
			end
		end
		local velocity = cast.Root.AssemblyLinearVelocity
		local walking = Vector3.new(velocity.X, 0, velocity.Z).Magnitude > WALKING
		cast.Lower += ((if walking then 0 else 1) - cast.Lower) * math.min(dt * LEG_BLEND, 1)
		if time < LovePillarPose.Planted[cast.Move] then
			cast.Lower = 1
		end
		local height = SkillPose.HeightScale(cast.Character, cast.Root)
		SkillPose.Write(cast.Joints, pose, drop * height, weight, weight * cast.Lower)
	end
end

-- Namlu ----------------------------------------------------------------------------------------------
-- Eğrinin noktalarını points'e yazar: kabzanın ucundan başlar, savrulma, sarılma ve süzülme eğrilerinin karışımına akar.
local function curve(cast: Cast, now: number, tip: CFrame)
	local time = now - cast.Start
	local center = cast.Root.Position
	local active = time < LovePillarPose.Time[cast.Move]
	local lashing, coil, open = 0, 0, 0
	if active and cast.Move == "Dance" then
		lashing = math.min(ease(time / 0.1, 2), 1 - math.clamp((time - 0.76) / 0.2, 0, 1) ^ 2)
	elseif active and cast.Move == "Whip" then
		lashing = math.min(ease((time - 0.05) / 0.09, 2), 1 - math.clamp((time - 0.34) / 0.18, 0, 1) ^ 2)
	elseif active then
		local bloom = LovePillarPose.Bloom
		coil = ease(time / 0.2, 2) * (1 - math.clamp((time - bloom - 0.25) / 0.3, 0, 1) ^ 2)
		open = ease((time - bloom) / 0.16, 3)
	end
	cast.Reach = lashing
	local lead = cast.Yaw + LovePillarPose.Turn(time, cast.Move)
	local reach = 17 * lashing
	local drift = Vector3.new(cast.Drift.X, 0, cast.Drift.Z)
	for k = 0, SEGMENTS do
		local s = k / SEGMENTS
		local straight = tip.Position + tip.UpVector * (HILT_LONG + 2 * s)
		-- Süzülen kurdele: bedenin çevresinde gevşek bir tur, koşarken geride kalır.
		local around = now * 1.6 - s * 5.4
		local float = center
			+ Vector3.new(-math.sin(around), 0, -math.cos(around)) * (2.5 + 0.9 * s)
			+ UP * (0.9 - 2.3 * s + 0.35 * math.sin(s * 9 - now * 6))
			- drift * 0.2 * s ^ 1.3
		local goal = float
		if coil > 0 then
			local turn = lead + time * 9 - s * 11.5
			local far = (1.75 + 0.5 * s) * (1 + 1.7 * open)
			goal = goal:Lerp(
				center
					+ Vector3.new(-math.sin(turn), 0, -math.cos(turn)) * far
					+ UP * (2.4 - 4.9 * s + open * (0.8 + 1.2 * math.sin(s * 10 + time * 16))),
				coil
			)
		end
		if lashing > 0 then
			-- Uç gecikir: namlu dışa doğru açılan bir sarmal olur, üstünde dalga yürür.
			local turn = lead - 2.3 * s ^ 1.2
			local wave = math.sin(s * 10 - time * 34)
			local out = Vector3.new(-math.sin(turn), 0, -math.cos(turn))
			goal = goal:Lerp(
				center
					+ out * math.max(reach * s ^ 0.85, 1.5)
					+ UP * (0.4 + 1.5 * wave * s ^ 0.7 + 0.9 * math.sin(turn * 2)),
				lashing
			)
		end
		points[k + 1] = straight:Lerp(goal, ease(s / 0.22, 2))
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
	local step = math.max(now - cast.Seen, 0)
	cast.Seen = now
	cast.Drift = cast.Drift:Lerp(cast.Root.AssemblyLinearVelocity, math.min(step * 8, 1))
	local finish = math.max(cast.Start + LovePillarPose.Time[cast.Move], cast.RushUntil)
	local shown = math.min((now - cast.Born) / SWORD_FADE, (finish - now) / SWORD_FADE, 1)
	local hand = cast.Hand
	local tip = if hand then hand.CFrame * cast.Grip else cast.Root.CFrame
	if cast.Sword then
		n += 1
		parts[n], cframes[n] = cast.Sword.Root, if shown > 0.3 then tip else park
	end
	curve(cast, now, tip)
	for k, shot in cast.Blades do
		local from, to = points[k], points[k + 1]
		local along = to - from
		local ink = cast.Inks[k]
		local wide = (BLADE_WIDE + (TIP_WIDE - BLADE_WIDE) * (k / SEGMENTS) ^ 1.6) * (1 + 0.5 * cast.Reach)
		local hidden = shown <= 0.05
		-- Namlu boyunca yavaşça bükülür, ışığı bir yüzden öbürüne geçer.
		local hint = UP + Vector3.new(math.sin(k * 0.5 + now * 3), 0, math.cos(k * 0.5 + now * 3)) * 0.7
		local frame = if hidden then park else SoulMesh.Aim(from + along / 2, along, hint)
		local long = along.Magnitude * 1.12
		n += 1
		parts[n] = shot.Part
		cframes[n] = if hidden then park else SoulMesh.Place(shot, frame, Vector3.new(wide * shown, long, wide * shown))
		if ink then
			n += 1
			parts[n] = ink.Part
			cframes[n] = if hidden
				then park
				else SoulMesh.Place(ink, frame, Vector3.new(wide * shown, long, wide * shown))
		end
	end

	local rush = cast.RushFrom
	if rush and not cast.Bloomed and now - rush >= LovePillarPose.Bloom then
		cast.Bloomed = true
		local root = cast.Root
		local at = root.Position
		SoulVfxKit.Shake(at, SHAKE_BLOOM, SHAKE_RANGE, PUSH_BLOOM)
		SoulVfxKit.Dust(at - UP * 2.8, 16)
		for k = 1, 3 do
			lash(now, root, cast.Yaw + k * 2.1, { 0, 0, 0.6 * k - 2.6 }, 7 + 1.5 * k, 2.6, 0.45)
		end
		for k = 1, 12 do
			local around = k * 0.5236
			local out = Vector3.new(math.sin(around), 0, math.cos(around))
			petal(now, at + out * 2, out * 14 + UP * random:NextNumber(4, 13), random:NextNumber(0.9, 1.6))
		end
		if #pulses < PULSES then
			local pulse: Pulse = { Root = root, Yaw = cast.Yaw, Start = now, Shots = {} }
			takeInto(pulse.Shots, "Heart", DEEP, true)
			takeInto(pulse.Shots, "Heart", PINK, true)
			takeInto(pulse.Shots, "Heart", CREAM, true)
			table.insert(pulses, pulse)
		end
	end
	if rush and now >= cast.NextHeart and now < cast.RushUntil and time > LovePillarPose.Bloom then
		cast.NextHeart = now + HEART_EVERY
		petal(
			now,
			cast.Root.Position
				+ Vector3.new(random:NextNumber(-1.6, 1.6), random:NextNumber(-2, 0.5), random:NextNumber(-1.6, 1.6)),
			UP * 3.5 - cast.Drift * 0.15,
			random:NextNumber(0.55, 0.85)
		)
	end
	return n
end

-- Parçaları ve yerlerini listelere ekler, yeni uzunluğu döner. park: görünmeyen parçanın yeri.
function LovePillarVFX.Render(now: number, parts: { BasePart }, cframes: { CFrame }, n: number, park: CFrame): number
	clock = now
	for index = #casts, 1, -1 do
		local cast = casts[index]
		local humanoid = cast.Character:FindFirstChildOfClass("Humanoid")
		local dead = humanoid ~= nil and humanoid.Health <= 0
		local over = now - cast.Start >= LovePillarPose.Time[cast.Move] and now >= cast.RushUntil
		if cast.Root.Parent == nil or dead or over then
			release(cast)
			table.remove(casts, index)
		else
			n = renderCast(cast, now, parts, cframes, n, park)
		end
	end
	for index = #lashes, 1, -1 do
		local shown = lashes[index]
		if now - shown.Start >= shown.Time then
			SoulMesh.GiveAll(shown.Shots)
			table.remove(lashes, index)
		else
			n = renderLash(shown, now, parts, cframes, n, park)
		end
	end
	for index = #petals, 1, -1 do
		local shown = petals[index]
		if now - shown.Start >= PETAL_TIME then
			SoulMesh.Give(shown.Shot)
			table.remove(petals, index)
		else
			n = renderPetal(shown, now, parts, cframes, n, park)
		end
	end
	for index = #stars, 1, -1 do
		local shown = stars[index]
		if now - shown.Start >= shown.Time then
			SoulMesh.Give(shown.Shot)
			table.remove(stars, index)
		else
			n = renderStar(shown, now, parts, cframes, n, park)
		end
	end
	for index = #pulses, 1, -1 do
		local shown = pulses[index]
		if now - shown.Start >= PULSE_TIME then
			SoulMesh.GiveAll(shown.Shots)
			table.remove(pulses, index)
		else
			n = renderPulse(shown, now, parts, cframes, n)
		end
	end
	return n
end

function LovePillarVFX.Init(parent: Instance, park: CFrame)
	SoulVfxKit.FillProps(swords, "LoveHilt", CASTERS, parent, park)
	SoulMesh.Reserve("Blade", SEGMENTS * CASTERS)
	SoulMesh.Reserve("BladeInk", SEGMENTS * CASTERS)
	for _, look in LAYERS do
		SoulMesh.Reserve(look.Kind, LASHES)
	end
	SoulMesh.Reserve("Twinkle", STARS)
	SoulMesh.Reserve("Heart", PETALS + 3 * PULSES)
	RunService.PreSimulation:Connect(applyPoses)
end

return LovePillarVFX
