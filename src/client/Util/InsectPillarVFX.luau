--!strict
-- Insect Pillar'ın Q görselleri (sadece istemci, hasar yok):
--   * Cast ("InsectCast", Q'da bir kez, oyuncuya bağlı; Direction = en yakın hedef, Radius = menzil): karakter
--     Util/InsectPillarPose hareketini oynar. Elinde iğne gibi ince kılıç (assets/SoulWeapons/InsectNeedle), sırtında çırpan
--     büyük kelebek kanatları belirir; kılıçtan ışıktan bir iğne fırlar, yerde menzile kadar halka açılır.
--   * Stab ("ButterflyStab", hedef başına bir kez; Direction = saplayanın yönü, Radius = hedefin boyu): yukarıdan ışıktan
--     bir iğne saplanır, iğnenin dibinde büyük bir kelebek açılır; iğne sönünce kelebek uçar. Zehir halkası, damlalar, sis
--     ve küçük kelebekler dağılır.
-- Kanatlar, iğne, damla ve halka Util/ButterflyMesh'in pürüzsüz şekilleridir; mesh kurulamazsa kanatlar parçalı modele
-- (assets/SoulWeapons/InsectWing), diğerleri havuzdaki parçalara düşer.
-- Parçalar Util/SoulVfxKit havuzundan gelir; yerlerini ProjectileRenderer'ın kare döngüsü taşır (Render).
local RunService = game:GetService("RunService")

local ButterflyMesh = require(script.Parent.ButterflyMesh)
local InsectPillarPose = require(script.Parent.InsectPillarPose)
local ModelTemplate = require(script.Parent.ModelTemplate)
local SkillPose = require(script.Parent.SkillPose)
local SoulVfxKit = require(script.Parent.SoulVfxKit)

type Cast = {
	UserId: number,
	Character: Model,
	Root: BasePart,
	Start: number,
	Yaw: number, -- hedefin yönü
	Range: number,
	Joints: SkillPose.Joints,
	Lower: number, -- bacakların poz ağırlığı (yürürken 0)
	Needle: SoulVfxKit.Prop?,
	Hand: BasePart?,
	Grip: CFrame,
	Wings: { SoulVfxKit.Prop }, -- sağ, sol
	Lance: { Shot }, -- dış, iç
	Rings: { Shot },
	Floor: Shot?,
	Moths: { Moth },
	Thrust: boolean,
}
type Kind = "Needle" | "Drop" | "Ring"
type Shot = { Kind: Kind, Part: BasePart }
type Moth = { Wings: { SoulVfxKit.Prop }, From: Vector3, Drift: Vector3, Phase: number, Delay: number }
type Drop = { Shot: Shot, Way: Vector3, Length: number }
type Stab = {
	Ground: Vector3,
	At: Vector3, -- iğnenin saplandığı yer, kelebeğin ortası
	Start: number, -- saplama anı
	Yaw: number,
	Size: number,
	Pierced: boolean,
	Pin: { Shot }, -- dış, iç
	Wings: { SoulVfxKit.Prop },
	Body: Shot?,
	Phase: number,
	Moths: { Moth },
	Drops: { Drop },
	Ring: Shot?,
}

local WHITE, LILAC = Color3.fromRGB(252, 244, 255), Color3.fromRGB(214, 160, 255)
local VIOLET, PURPLE = Color3.fromRGB(150, 70, 240), Color3.fromRGB(112, 40, 190)
local DARK = Color3.fromRGB(30, 16, 46)

local CASTERS, BUTTERFLIES, MOTHS = 4, 16, 24 -- aynı anda çizilen oyuncu, büyük ve küçük kelebek
local GRIP = CFrame.Angles(math.pi, 0, 0) -- kılıç kolun uzantısında
local R6_HAND = CFrame.new(0, -1.02, 0)
local FOOT = Vector3.new(0, 2.9, 0) -- kökün yerden yüksekliği
local FALLBACK: { [Kind]: "Spike" | "Block" } = { Needle = "Block", Drop = "Spike", Ring = "Block" }
local SHOTS: { [Kind]: number } = { Needle = 48, Drop = 56, Ring = 28 }
-- Sırttaki kanatlar: yeri, boyu, ömrü (sn).
local BACK, BACK_SCALE, BACK_TIME = CFrame.new(0, 0.7, 0.8), 1.45, 0.8
-- Fırlayan ışık iğnesi: boyu, kalınlığı, gittiği yer (stud), ömrü (sn).
local LANCE_LONG, LANCE_WIDE, LANCE_REACH, LANCE_TIME = 17, 1.5, 9, 0.3
local SPEED_RINGS, SPEED_GAP, SPEED_SIZE, SPEED_TIME = 3, 3.6, 5.5, 0.28
local FLOOR_TIME = 0.4
local CAST_MOTHS = 4
local SPREAD = 0.16 -- sn; hedeflerdeki saplamalar bu aralıkta art arda gelir
-- Hedefe saplanan iğne: boyu, kalınlığı (stud), dikliği, saplı kaldığı süre (sn).
local PIN_LONG, PIN_WIDE, PIN_TILT, PIN_TIME = 8.5, 0.7, math.rad(-58), 0.5
local WING_SCALE, SMALL_SCALE = 1.15, 0.36
local FLY_TIME, FLY_RISE = 1.25, 6 -- sn, stud: kelebeğin ömrü ve yükselmesi
local FLAP, FLAP_ANGLE = 22, 1 -- rad/sn, rad
local FACE = math.rad(-52) -- kelebek kameraya doğru yatar
local TARGET_MOTHS, MOTH_TIME = 2, 0.95
local DROPS, DROP_TIME = 5, 0.36
local RING_SIZE, RING_TIME = 5.2, 0.4 -- hedefin boyunun katı, sn
local MIST = 5 -- hedef başına sis parçacığı
local SPARKLES, CAST_SPARKLES = 9, 22
local SHAKE_CAST, SHAKE_HIT, SHAKE_RANGE = 0.3, 0.14, 45
local CAST_TIME = 1.2 -- sn; küçük kelebekler dahil
local WALKING, LEG_BLEND = 1.5, 12 -- stud/sn, 1/sn

local InsectPillarVFX = {}

local needles: { SoulVfxKit.Prop } = {}
-- Sağ ve sol kanatların havuzları.
type WingPool = { { SoulVfxKit.Prop } }
local backWings: WingPool = { {}, {} }
local wings: WingPool = { {}, {} }
local smallWings: WingPool = { {}, {} }
local shots: { [Kind]: { BasePart } } = { Needle = {}, Drop = {}, Ring = {} }
local smooth = false -- mesh'ler hazır
local sparkleAnchor: BasePart
local sparkles: ParticleEmitter
local mist: ParticleEmitter -- mor zehir sisi
local casts: { Cast } = {}
local stabs: { Stab } = {}
local clock = 0
local pose: { [string]: CFrame } = {}
local random = Random.new()
local ease = SoulVfxKit.EaseOut

-- Kanat çifti: menteşe frame'in ekseninde (+Y baş yönü); angle: 0 düz, pi/2 kapalı.
local function wingFrame(frame: CFrame, index: number, angle: number): CFrame
	-- Parçalı modelin sol kanadı sağın arkaya çevrilmişidir.
	return frame * CFrame.Angles(0, if index == 1 then -angle elseif smooth then angle else angle + math.pi, 0)
end

local function takeWings(pool: WingPool, scale: number): { SoulVfxKit.Prop }
	local pair = {}
	if #pool[1] > 0 and #pool[2] > 0 then
		for index = 1, 2 do
			pair[index] = SoulVfxKit.TakeProp(pool[index], scale) :: SoulVfxKit.Prop
		end
	end
	return pair
end

local function giveWings(pool: WingPool, pair: { SoulVfxKit.Prop })
	for index, wing in pair do
		SoulVfxKit.GiveProp(pool[index], wing)
	end
end

local function takeShot(kind: Kind, color: Color3, transparency: number): Shot?
	local part: BasePart?
	if smooth then
		part = table.remove(shots[kind])
		if part then
			SoulVfxKit.Unpark(part)
			part.Color = color
			part.Material = Enum.Material.Neon
		end
	elseif kind ~= "Ring" then
		part = SoulVfxKit.Take(FALLBACK[kind], color, true)
	end
	if part == nil then
		return nil
	end
	part.Transparency = transparency
	return { Kind = kind, Part = part }
end

local function giveShot(shot: Shot)
	if smooth and shot.Part:IsA("MeshPart") then
		table.insert(shots[shot.Kind], shot.Part)
		SoulVfxKit.Park(shot.Part)
	else
		SoulVfxKit.Give(FALLBACK[shot.Kind], shot.Part)
	end
end

local function takeAll(kind: Kind, looks: { { any } }): { Shot }
	local list = {}
	for _, look in looks do
		local shot = takeShot(kind, look[1], look[2])
		if shot then
			table.insert(list, shot)
		end
	end
	return list
end

local function sparkle(position: Vector3, count: number)
	sparkleAnchor.CFrame = CFrame.new(position)
	sparkles:Emit(count)
end

local function newMoth(from: Vector3, spread: number, rise: number, delay: number): Moth
	local angle = random:NextNumber(0, 6.28)
	return {
		Wings = takeWings(smallWings, SMALL_SCALE),
		From = from,
		Drift = Vector3.new(math.cos(angle) * spread, rise * random:NextNumber(0.7, 1.2), math.sin(angle) * spread),
		Phase = random:NextNumber(0, 6.28),
		Delay = delay,
	}
end

local function renderMoth(
	moth: Moth,
	age: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local time = age - moth.Delay
	local share = time / MOTH_TIME
	local beat = 0.2 + 1.15 * (0.5 + 0.5 * math.sin(time * FLAP * 1.4 + moth.Phase))
	if share > 0.88 then
		beat += (1.55 - beat) * math.min((share - 0.88) / 0.12, 1)
	end
	local curl = Vector3.new(math.sin(time * 8 + moth.Phase), 0, math.cos(time * 6.5 + moth.Phase)) * 0.7
	local frame = CFrame.new(moth.From + moth.Drift * ease(share, 1.6) + curl)
		* CFrame.Angles(0, moth.Phase + time * 1.8, 0)
		* CFrame.Angles(FACE, 0, 0)
	for index, wing in moth.Wings do
		n += 1
		parts[n] = wing.Root
		cframes[n] = if share <= 0 or share >= 1 then park else wingFrame(frame, index, beat)
	end
	return n
end

-- Oyuncu --------------------------------------------------------------------------------------------
local function finish(index: number)
	local cast = casts[index]
	SkillPose.Restore(cast.Joints)
	if cast.Needle then
		SoulVfxKit.GiveProp(needles, cast.Needle)
	end
	giveWings(backWings, cast.Wings)
	for _, shot in cast.Lance do
		giveShot(shot)
	end
	for _, shot in cast.Rings do
		giveShot(shot)
	end
	if cast.Floor then
		giveShot(cast.Floor)
	end
	for _, moth in cast.Moths do
		giveWings(smallWings, moth.Wings)
	end
	table.remove(casts, index)
end

-- range: saplamanın menzili (yerdeki halka).
function InsectPillarVFX.Cast(now: number, userId: number, root: BasePart, yaw: number, range: number)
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
		Yaw = yaw,
		Range = range,
		Joints = SkillPose.JointsOf(character),
		Lower = 1,
		Needle = nil,
		Hand = nil,
		Grip = GRIP,
		Wings = takeWings(backWings, BACK_SCALE),
		Lance = takeAll("Needle", { { VIOLET, 0.3 }, { WHITE, 0 } }),
		Rings = {},
		Floor = takeShot("Ring", VIOLET, 0.2),
		Moths = {},
		Thrust = false,
	}
	local hand, arm = character:FindFirstChild("RightHand"), character:FindFirstChild("Right Arm")
	if hand and hand:IsA("BasePart") then
		cast.Hand = hand
		cast.Needle = SoulVfxKit.TakeProp(needles, math.clamp(root.Size.Y / 2, 0.7, 1.5))
	elseif arm and arm:IsA("BasePart") then
		cast.Hand, cast.Grip = arm, R6_HAND * GRIP
		cast.Needle = SoulVfxKit.TakeProp(needles, 1)
	end
	for _ = 1, SPEED_RINGS do
		local ring = takeShot("Ring", LILAC, 0)
		if ring then
			table.insert(cast.Rings, ring)
		end
	end
	for k = 1, CAST_MOTHS do
		table.insert(cast.Moths, newMoth(root.Position, 5, 4, InsectPillarPose.Stab + k * 0.03))
	end
	SoulVfxKit.Dust(root.Position - FOOT, 3)
	table.insert(casts, cast)
end

-- Eklemler fizikten hemen önce yazılır: animasyonun o karedeki pozunun üstüne gelir.
local function applyPoses(dt: number)
	for _, cast in casts do
		local time = clock - cast.Start
		local weight = InsectPillarPose.Weight(time)
		local drop = InsectPillarPose.Sample(time, pose)
		if time < InsectPillarPose.Turned then
			-- Q karakteri çevirmez; gövde hedefe burada döner.
			local look = cast.Root.CFrame.LookVector
			pose.LowerTorso = CFrame.Angles(0, cast.Yaw - math.atan2(-look.X, -look.Z), 0) * pose.LowerTorso
		end
		local velocity = cast.Root.AssemblyLinearVelocity
		local walking = Vector3.new(velocity.X, 0, velocity.Z).Magnitude > WALKING
		cast.Lower += ((if walking and time > InsectPillarPose.Turned then 0 else 1) - cast.Lower) * math.min(
			dt * LEG_BLEND,
			1
		)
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
	if cast.Needle and cast.Hand then
		n += 1
		parts[n], cframes[n] = cast.Needle.Root, cast.Hand.CFrame * cast.Grip
	end
	local base = CFrame.new(cast.Root.Position) * CFrame.Angles(0, cast.Yaw, 0)
	-- Sırtta kapalı belirir, saplarken sonuna kadar açılır, iki kez çırpıp kapanır.
	local open = ease((time - 0.02) / 0.1, 2)
	local angle = 1.5 - 1.35 * open + 0.45 * (0.5 - 0.5 * math.cos(math.max(time - 0.2, 0) * 21))
	local shut = math.clamp((time - BACK_TIME + 0.14) / 0.14, 0, 1)
	angle += (1.56 - angle) * shut
	for index, wing in cast.Wings do
		n += 1
		parts[n] = wing.Root
		cframes[n] = if time >= BACK_TIME
			then park
			else wingFrame(base * BACK * CFrame.Angles(math.rad(-20), 0, 0), index, angle)
	end
	local since = time - InsectPillarPose.Stab + 0.02
	if since >= 0 and not cast.Thrust then
		cast.Thrust = true
		local front = (base * CFrame.new(0, 0.6, -4)).Position
		sparkle(front, CAST_SPARKLES)
		SoulVfxKit.Flash(now, front, 1.1)
		SoulVfxKit.Shake(front, SHAKE_CAST, SHAKE_RANGE)
	end
	-- Işıktan iğne: kılıçtan fırlar, incelerek söner.
	local push = ease(since / 0.09, 2)
	local thin = 1 - math.clamp((since - 0.1) / (LANCE_TIME - 0.1), 0, 1) ^ 1.5
	for k, shot in cast.Lance do
		n += 1
		parts[n] = shot.Part
		if since <= 0 or thin <= 0.03 then
			cframes[n] = park
			continue
		end
		local wide = LANCE_WIDE * thin * (if k == 1 then 1 else 0.45)
		local long = LANCE_LONG * (0.35 + 0.65 * push) * (if k == 1 then 1 else 1.08)
		SoulVfxKit.Fit(shot.Part, Vector3.new(wide, wide, long))
		cframes[n] = base * CFrame.new(0, 0.6, -1.5 - LANCE_REACH * push) * CFrame.Angles(0, math.pi, 0)
	end
	-- İğnenin geçtiği yerde dik halkalar.
	for k, shot in cast.Rings do
		local share = (since - k * 0.025) / SPEED_TIME
		n += 1
		parts[n] = shot.Part
		if share <= 0 or share >= 1 then
			cframes[n] = park
			continue
		end
		local wide = (SPEED_SIZE - k) * ease(share, 2.5)
		SoulVfxKit.Fit(shot.Part, Vector3.new(wide, 0.4 * (1 - share), wide))
		shot.Part.Transparency = share * share
		cframes[n] = base * CFrame.new(0, 0.6, -2 - k * SPEED_GAP) * CFrame.Angles(math.pi / 2, 0, 0)
	end
	-- Yerde menzile kadar açılan halka.
	local floor = cast.Floor
	if floor then
		local share = since / FLOOR_TIME
		n += 1
		parts[n] = floor.Part
		if share <= 0 or share >= 1 then
			cframes[n] = park
		else
			local wide = math.max(2 * cast.Range * ease(share, 2.5), 1)
			SoulVfxKit.Fit(floor.Part, Vector3.new(wide, 0.3, wide))
			floor.Part.Transparency = 0.2 + 0.8 * share * share
			cframes[n] = CFrame.new(cast.Root.Position - FOOT + Vector3.new(0, 0.15, 0))
		end
	end
	for _, moth in cast.Moths do
		n = renderMoth(moth, time, parts, cframes, n, park)
	end
	return n
end

-- Hedef ----------------------------------------------------------------------------------------------
-- ground: hedefin altındaki yer, yaw: saplayandan hedefe yön, size: hedefin yarıçapı ve payı (stud).
function InsectPillarVFX.Stab(now: number, ground: Vector3, size: number, yaw: number)
	local at = ground + Vector3.new(0, size * 1.6, 0)
	local stab: Stab = {
		Ground = ground,
		At = at,
		Start = now + InsectPillarPose.Stab + random:NextNumber(0, SPREAD),
		Yaw = yaw + random:NextNumber(-0.35, 0.35),
		Size = size,
		Pierced = false,
		Pin = takeAll("Needle", { { VIOLET, 0.25 }, { WHITE, 0 } }),
		Wings = takeWings(wings, WING_SCALE),
		Body = takeShot("Needle", DARK, 0),
		Phase = random:NextNumber(0, 6.28),
		Moths = {},
		Drops = {},
		Ring = takeShot("Ring", LILAC, 0),
	}
	if stab.Body then
		stab.Body.Part.Material = Enum.Material.SmoothPlastic
	end
	for k = 1, TARGET_MOTHS do
		table.insert(stab.Moths, newMoth(at, 4.5, 5, 0.05 + 0.1 * k))
	end
	for k = 1, DROPS do
		local shot = takeShot("Drop", if k % 2 == 0 then VIOLET else LILAC, 0)
		if shot then
			local angle = 2 * math.pi * k / DROPS + stab.Phase
			table.insert(stab.Drops, {
				Shot = shot,
				Way = Vector3.new(math.cos(angle), random:NextNumber(0.5, 1.2), math.sin(angle)).Unit,
				Length = random:NextNumber(0.9, 1.6),
			})
		end
	end
	table.insert(stabs, stab)
end

local function release(index: number)
	local stab = stabs[index]
	giveWings(wings, stab.Wings)
	for _, shot in stab.Pin do
		giveShot(shot)
	end
	if stab.Body then
		giveShot(stab.Body)
	end
	if stab.Ring then
		giveShot(stab.Ring)
	end
	for _, moth in stab.Moths do
		giveWings(smallWings, moth.Wings)
	end
	for _, drop in stab.Drops do
		giveShot(drop.Shot)
	end
	stabs[index] = stabs[#stabs]
	stabs[#stabs] = nil
end

local function renderStab(
	stab: Stab,
	now: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local age = now - stab.Start
	if age >= 0.05 and not stab.Pierced then
		stab.Pierced = true
		sparkle(stab.At, SPARKLES)
		mist:Emit(MIST)
		SoulVfxKit.Shake(stab.At, SHAKE_HIT, SHAKE_RANGE)
	end
	local turn = CFrame.new(stab.At) * CFrame.Angles(0, stab.Yaw, 0)

	-- İğne yukarıdan, saplayanın yönünden iner; saplı kalır, sonra incelerek söner.
	local drop = 1 - ease(age / 0.06, 1)
	local thin = 1 - math.clamp((age - PIN_TIME + 0.12) / 0.12, 0, 1)
	for k, shot in stab.Pin do
		n += 1
		parts[n] = shot.Part
		if age <= 0 or thin <= 0.03 then
			cframes[n] = park
			continue
		end
		local wide = PIN_WIDE * thin * (if k == 1 then 1 else 0.45)
		SoulVfxKit.Fit(shot.Part, Vector3.new(wide, wide, PIN_LONG * (if k == 1 then 1 else 1.05)))
		cframes[n] = turn * CFrame.Angles(PIN_TILT, 0, 0) * CFrame.new(0, 0, PIN_LONG * 0.28 + 9 * drop)
	end

	-- Kelebek iğnenin dibinde açılır, titrer; iğne sönünce kanat çırparak uçar ve kapanıp kaybolur.
	local shown = age > 0.05 and age < FLY_TIME
	local free = math.clamp((age - PIN_TIME + 0.08) / (FLY_TIME - PIN_TIME + 0.08), 0, 1)
	local angle = 1.5 - 1.42 * ease((age - 0.05) / 0.12, 3)
	if free <= 0 then
		angle += 0.1 * (0.5 + 0.5 * math.sin(age * 45 + stab.Phase))
	else
		angle += FLAP_ANGLE * (0.5 - 0.5 * math.cos((age - PIN_TIME + 0.08) * FLAP))
		if free > 0.86 then
			angle += (1.56 - angle) * (free - 0.86) / 0.14
		end
	end
	local sway = math.sin(free * 7) * 0.9
	local fly = turn
		* CFrame.new(sway, stab.Size * 0.35 + FLY_RISE * free ^ 1.4, 0)
		* CFrame.Angles(FACE, 0, -sway * 0.25)
	for index, wing in stab.Wings do
		n += 1
		parts[n] = wing.Root
		cframes[n] = if shown then wingFrame(fly, index, angle) else park
	end
	if stab.Body then
		n += 1
		parts[n] = stab.Body.Part
		SoulVfxKit.Fit(stab.Body.Part, Vector3.new(0.3, 0.3, 2.3))
		cframes[n] = if shown and #stab.Wings > 0 then fly * CFrame.Angles(math.pi / 2, 0, 0) else park
	end
	for _, moth in stab.Moths do
		n = renderMoth(moth, age, parts, cframes, n, park)
	end

	local since = age - 0.05
	local ring = stab.Ring
	if ring then
		local share = since / RING_TIME
		n += 1
		parts[n] = ring.Part
		if share <= 0 or share >= 1 then
			cframes[n] = park
		else
			local wide = stab.Size * RING_SIZE * ease(share, 2.5)
			SoulVfxKit.Fit(ring.Part, Vector3.new(wide, 0.35, wide))
			ring.Part.Transparency = share * share
			cframes[n] = CFrame.new(stab.Ground + Vector3.new(0, 0.2, 0))
		end
	end
	local splash = since / DROP_TIME
	for _, each in stab.Drops do
		n += 1
		parts[n] = each.Shot.Part
		if splash <= 0 or splash >= 1 then
			cframes[n] = park
			continue
		end
		-- Damla yay çizer, sivri ucu geride kalır.
		local out = each.Way * stab.Size * (0.5 + 2.4 * ease(splash, 1.6))
		local way = each.Way - Vector3.new(0, 2 * splash, 0)
		local size = each.Length * (1 - 0.6 * splash)
		SoulVfxKit.Fit(
			each.Shot.Part,
			if smooth then Vector3.new(size * 0.5, size, size * 0.5) else Vector3.one * size * 0.4
		)
		cframes[n] = CFrame.new(stab.At + out - Vector3.new(0, 4 * splash * splash, 0))
			* CFrame.Angles(0, math.atan2(-way.X, -way.Z), 0)
			* CFrame.Angles(math.asin(math.clamp(way.Unit.Y, -1, 1)) + math.pi / 2, 0, 0)
	end
	return n
end

-- Parçaları ve yerlerini listelere ekler, yeni uzunluğu döner. park: görünmeyen parçanın yeri.
function InsectPillarVFX.Render(now: number, parts: { BasePart }, cframes: { CFrame }, n: number, park: CFrame): number
	clock = now
	for index = #casts, 1, -1 do
		local cast = casts[index]
		local humanoid = cast.Character:FindFirstChildOfClass("Humanoid")
		local dead = humanoid ~= nil and humanoid.Health <= 0
		if cast.Root.Parent == nil or dead or now - cast.Start >= CAST_TIME then
			finish(index)
		else
			n = renderCast(cast, now, parts, cframes, n, park)
		end
	end
	for index = #stabs, 1, -1 do
		local stab = stabs[index]
		if now - stab.Start >= FLY_TIME + 0.05 then
			release(index)
		else
			n = renderStab(stab, now, parts, cframes, n, park)
		end
	end
	return n
end

local function fillWings(
	pool: WingPool,
	templates: { Model },
	scale: number,
	count: number,
	parent: Instance,
	park: CFrame
)
	for index, template in templates do
		for _ = 1, count do
			local copy, root = ModelTemplate.CloneWithRoot(template)
			local model = copy :: Model
			model:ScaleTo(scale)
			model:PivotTo(park)
			model.Parent = parent
			table.insert(pool[index], { Model = model, Root = root, Scale = scale })
		end
	end
end

local function newSparkles(parent: Instance, park: CFrame)
	sparkleAnchor = Instance.new("Part")
	sparkleAnchor.Name = "Emitter"
	sparkleAnchor.Size = Vector3.one
	sparkleAnchor.Transparency = 1
	sparkleAnchor.Anchored = true
	sparkleAnchor.CFrame = park
	ModelTemplate.QuietPart(sparkleAnchor)
	sparkles = Instance.new("ParticleEmitter")
	sparkles.Enabled = false
	sparkles.Color = ColorSequence.new(WHITE, VIOLET)
	sparkles.LightEmission = 1
	sparkles.Size = NumberSequence.new(0.9, 0)
	sparkles.Lifetime = NumberRange.new(0.4, 0.9)
	sparkles.Speed = NumberRange.new(5, 17)
	sparkles.SpreadAngle = Vector2.new(180, 180)
	sparkles.Drag = 3
	sparkles.Rotation = NumberRange.new(0, 360)
	sparkles.Parent = sparkleAnchor
	mist = Instance.new("ParticleEmitter")
	mist.Enabled = false
	mist.Texture = "rbxasset://textures/particles/smoke_main.dds"
	mist.Color = ColorSequence.new(VIOLET, PURPLE)
	mist.LightEmission = 0.4
	mist.Size = NumberSequence.new(1.6, 4.2)
	mist.Transparency = NumberSequence.new(0.45, 1)
	mist.Lifetime = NumberRange.new(0.6, 1.1)
	mist.Speed = NumberRange.new(2, 6)
	mist.SpreadAngle = Vector2.new(180, 180)
	mist.Drag = 3
	mist.Rotation = NumberRange.new(0, 360)
	mist.RotSpeed = NumberRange.new(-60, 60)
	mist.Parent = sparkleAnchor
	sparkleAnchor.Parent = parent
end

function InsectPillarVFX.Init(parent: Instance, park: CFrame)
	SoulVfxKit.FillProps(needles, "InsectNeedle", CASTERS, parent, park)
	newSparkles(parent, park)
	-- Mesh kurulumu bekler; o sırada açılış durmaz.
	task.spawn(function()
		local meshes = ButterflyMesh.Build()
		if meshes == nil then
			for index = 1, 2 do
				SoulVfxKit.FillProps(backWings[index], "InsectWing", CASTERS, parent, park)
				SoulVfxKit.FillProps(wings[index], "InsectWing", BUTTERFLIES, parent, park)
			end
			return
		end
		for kind, count in SHOTS do
			local source: MeshPart = (meshes :: any)[kind]
			for _ = 1, count do
				local part = source:Clone()
				part.Name = kind
				part.CFrame = park
				part.Parent = parent
				table.insert(shots[kind], part)
			end
		end
		fillWings(backWings, meshes.Wings, BACK_SCALE, CASTERS, parent, park)
		fillWings(wings, meshes.Wings, WING_SCALE, BUTTERFLIES, parent, park)
		fillWings(smallWings, meshes.SmallWings, SMALL_SCALE, MOTHS, parent, park)
		smooth = true
	end)
	RunService.PreSimulation:Connect(applyPoses)
end

return InsectPillarVFX
