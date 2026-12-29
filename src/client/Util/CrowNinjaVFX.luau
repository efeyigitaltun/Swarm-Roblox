--!strict
-- Crow Ninja'nın Q ve ulti görselleri (sadece istemci, hasar yok; tasarım: Osman'ın CrowNinja.zip'i ve alev örneği):
--   * Cast ("CrowCast" / "CrowMoonCast", bir kez, oyuncuya bağlı): karakter Util/CrowNinjaPose hareketini oynar, sol elinde
--     kısa kılıç (assets/SoulWeapons/CrowTanto) belirir, gözü parlar. Q'da gözden aleve anlık bir bakış çizgisi uzanır.
--   * Flame ("BlackFlame", sunucu alev sürdükçe yeniler): bakılan yerde bir anda parlayan, mürekkep gibi yukarı akan kapkara alev;
--     içinden kargalar fırlar. Büyük yarıçap yanan alan, küçük yarıçap yanan düşmandır (düşmanı izler).
--   * Moon ("RedMoon", sunucu ulti sürdükçe yeniler): yerde açılıp dönen dev göz (kara göz bebeği, halkalar, ters yöne dönen
--     dört orak), kenarda dalgalı kızıl duvar, üstünde karga sürüsü ve kızıl tüyler.
--   * Seal ("CrowSeal", ultide donan düşman başına bir kez): düşmanın altında küçük mühür, alanla birlikte söner.
-- Şekiller Util/SoulMesh'ten; yerlerini ProjectileRenderer'ın kare döngüsü taşır (Render).
local RunService = game:GetService("RunService")

local CrowNinjaPose = require(script.Parent.CrowNinjaPose)
local ModelTemplate = require(script.Parent.ModelTemplate)
local SkillPose = require(script.Parent.SkillPose)
local SoulMesh = require(script.Parent.SoulMesh)
local SoulVfxKit = require(script.Parent.SoulVfxKit)

type Shot = SoulMesh.Shot
type Crow = { Shot: Shot?, Phase: number, Size: number }
type Cast = {
	UserId: number,
	Character: Model,
	Root: BasePart,
	Start: number,
	Yaw: number,
	Reach: number, -- aleve uzaklık (Q)
	Ultimate: boolean,
	Joints: SkillPose.Joints,
	Lower: number, -- bacakların poz ağırlığı (yürürken 0)
	Blade: SoulVfxKit.Prop?,
	Hand: BasePart?,
	Grip: CFrame,
	Head: BasePart?,
	Star: Shot?,
	Iris: Shot?,
	Gaze: { BasePart }, -- bakış çizgisi: parlak öz, kızıl dış
	Opened: boolean,
}
type Tongue = { Shot: Shot, At: Vector3, Tall: number, Wide: number, Period: number, Phase: number }
type Fire = {
	Ground: Vector3,
	Goal: Vector3,
	Radius: number,
	Start: number,
	Last: number, -- son yenileme
	Tongues: { Tongue },
	Soot: Shot?,
	Crows: { Crow },
	NextPuff: number,
	Lit: boolean,
}
type Flyer = { Crow: Crow, Radius: number, Height: number, Speed: number, Angle: number }
type Leaf = { Shot: Shot, Radius: number, Height: number, Speed: number, Angle: number }
type Disc = { Shot: Shot, Wide: number, Tall: number, Lift: number, Spin: number, Delay: number, Clear: number }
type Moon = {
	Ground: Vector3,
	Radius: number,
	Start: number,
	Last: number,
	Discs: { Disc }, -- yerdeki göz ve duvar
	Flyers: { Flyer },
	Leaves: { Leaf },
}
type Seal = { Ground: Vector3, Radius: number, Start: number, Discs: { Disc } }

local BLACK = Color3.fromRGB(12, 9, 14)
local CRIMSON, BLOOD = Color3.fromRGB(226, 32, 44), Color3.fromRGB(130, 10, 26)
local GLOW, WHITE = Color3.fromRGB(255, 120, 96), Color3.fromRGB(255, 236, 240)
-- Alev Neon malzemeyle çizilir: ışık almaz, mürekkep gibi düz siyah kalır.
local VOID, ASH = Color3.fromRGB(2, 2, 3), Color3.fromRGB(20, 21, 26)

local CASTERS = 4
local SITES, OUTER = 7, 0.6 -- yanan alandaki alev kütlesi (biri ortada), diğerlerinin uzaklığı (yarıçapın katı)
local MAX_FIRES = 28
local FLYERS, LEAVES = 36, 16 -- ulti başına karga ve kızıl tüy
local BURST = 6 -- alevden fırlayan karga
local SEALS = 24
local BIG = 5 -- stud; bu yarıçaptan büyük alev alandır
local REFRESH = 0.5 -- sn; yenilenmeyen alev ve ay bu sürede söner
local GROW_TIME, FADE_TIME = 0.16, 0.3 -- sn
local FOLLOW = 3.5 -- stud; yanan düşmanın efekti bu kadar yakınındakiyle aynı sayılır
local GRIP = CFrame.Angles(math.rad(-105), 0, 0) -- kılıç yumruğun üstünden dik çıkar
local R6_HAND = CFrame.new(0, -1.02, 0)
local UP = Vector3.yAxis
local EYE = CFrame.new(0.24, 0.12, -0.62) -- başta sağ göz (baş boyunun katı)
local GAZE_TIME = 0.12 -- sn; bakış çizgisi
local BURST_TIME = 1 -- sn; alevden çıkan kargaların uçuşu
local OPEN_TIME = 0.45 -- sn; yerdeki gözün açılması
local SEAL_WAIT = 0.6 -- sn; alan gelmeden mührün ömrü
local PUFF_EVERY = 0.16 -- sn
local SHAKE_FLAME, SHAKE_MOON, SHAKE_RANGE = 0.22, 0.4, 60
local WALKING, LEG_BLEND = 1.5, 12 -- stud/sn, 1/sn

local CrowNinjaVFX = {}

local blades: { SoulVfxKit.Prop } = {}
local anchor: BasePart
local smoke: ParticleEmitter
local cinders: ParticleEmitter
local plumes: ParticleEmitter
local casts: { Cast } = {}
local fires: { Fire } = {}
local moons: { Moon } = {}
local seals: { Seal } = {}
local clock = 0
local pose: { [string]: CFrame } = {}
local random = Random.new()
local ease = SoulVfxKit.EaseOut
local place = SoulMesh.Place

local function emit(emitter: ParticleEmitter, position: Vector3, count: number)
	anchor.CFrame = CFrame.new(position)
	emitter:Emit(count)
end

-- Karga ---------------------------------------------------------------------------------------------
local function newCrow(size: number): Crow
	return { Shot = SoulMesh.Take("Bird", BLACK, false), Phase = random:NextNumber(0, 6.28), Size = size }
end

-- frame: gövdenin ortası, ön -Z. size 0'da gizlenir.
local function renderCrow(
	crow: Crow,
	frame: CFrame,
	size: number,
	now: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local shot = crow.Shot
	if shot == nil then
		return n
	end
	n += 1
	parts[n] = shot.Part
	if size <= 0.05 then
		cframes[n] = park
		return n
	end
	-- Kanat çırpma: şeklin yüksekliği değişir.
	local beat = 0.5 + 0.5 * math.sin(now * 14 + crow.Phase)
	local scale = size * crow.Size
	cframes[n] = place(shot, frame, Vector3.new(scale * (1.12 - 0.2 * beat), scale * (0.12 + 1.05 * beat), scale))
	return n
end

-- Oyuncu --------------------------------------------------------------------------------------------
local function finish(index: number)
	local cast = casts[index]
	SkillPose.Restore(cast.Joints)
	if cast.Blade then
		SoulVfxKit.GiveProp(blades, cast.Blade)
	end
	SoulMesh.Give(cast.Star)
	SoulMesh.Give(cast.Iris)
	for _, part in cast.Gaze do
		SoulVfxKit.Give("Block", part)
	end
	table.remove(casts, index)
end

-- reach: Q'da aleve uzaklık. ultimate: ulti hareketi.
function CrowNinjaVFX.Cast(now: number, userId: number, root: BasePart, yaw: number, reach: number, ultimate: boolean)
	for index = #casts, 1, -1 do
		if casts[index].UserId == userId then
			finish(index)
		end
	end
	local character = root.Parent
	if character == nil or not character:IsA("Model") then
		return
	end
	local head = character:FindFirstChild("Head")
	local cast: Cast = {
		UserId = userId,
		Character = character,
		Root = root,
		Start = now,
		Yaw = yaw,
		Reach = reach,
		Ultimate = ultimate,
		Joints = SkillPose.JointsOf(character),
		Lower = 1,
		Blade = nil,
		Hand = nil,
		Grip = GRIP,
		Head = if head and head:IsA("BasePart") then head else nil,
		Star = SoulMesh.Take("Star", if ultimate then CRIMSON else WHITE, true),
		Iris = SoulMesh.Take("Ring", CRIMSON, true),
		Gaze = {},
		Opened = false,
	}
	local hand, arm = character:FindFirstChild("LeftHand"), character:FindFirstChild("Left Arm")
	if hand and hand:IsA("BasePart") then
		cast.Hand = hand
		cast.Blade = SoulVfxKit.TakeProp(blades, 1.25 * math.clamp(root.Size.Y / 2, 0.7, 1.5))
	elseif arm and arm:IsA("BasePart") then
		cast.Hand, cast.Grip = arm, R6_HAND * GRIP
		cast.Blade = SoulVfxKit.TakeProp(blades, 1.25)
	end
	if not ultimate then
		for k = 1, 2 do
			local part = SoulVfxKit.Take("Block", if k == 1 then WHITE else CRIMSON, true)
			if part then
				table.insert(cast.Gaze, part)
			end
		end
	end
	table.insert(casts, cast)
end

-- Eklemler fizikten hemen önce yazılır: animasyonun o karedeki pozunun üstüne gelir.
local function applyPoses(dt: number)
	for _, cast in casts do
		local time = clock - cast.Start
		local weight = CrowNinjaPose.Weight(time, cast.Ultimate)
		local drop = CrowNinjaPose.Sample(time, cast.Ultimate, pose)
		local velocity = cast.Root.AssemblyLinearVelocity
		local walking = Vector3.new(velocity.X, 0, velocity.Z).Magnitude > WALKING
		if not cast.Ultimate then
			-- Q karakteri çevirmez; gövde aleve burada döner (yürürken sadece belden yukarısı).
			local look = cast.Root.CFrame.LookVector
			local turn = CFrame.Angles(0, cast.Yaw - math.atan2(-look.X, -look.Z), 0)
			local name = if walking then "UpperTorso" else "LowerTorso"
			pose[name] = turn * pose[name]
		end
		cast.Lower += ((if walking then 0 else 1) - cast.Lower) * math.min(dt * LEG_BLEND, 1)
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
	local open = if cast.Ultimate then CrowNinjaPose.UltimateOpen else CrowNinjaPose.SkillOpen
	if cast.Blade and cast.Hand then
		n += 1
		parts[n], cframes[n] = cast.Blade.Root, cast.Hand.CFrame * cast.Grip
	end
	local head = cast.Head
	local eye = if head then head.CFrame * CFrame.new(EYE.Position * head.Size.Y / 1.2) else cast.Root.CFrame
	if time >= open and not cast.Opened then
		cast.Opened = true
		emit(cinders, eye.Position, 8)
		emit(plumes, cast.Root.Position + UP, if cast.Ultimate then 16 else 7)
		if cast.Ultimate then
			SoulVfxKit.Shake(cast.Root.Position, SHAKE_MOON, SHAKE_RANGE)
		end
	end
	-- Göz: açılınca kameraya dönük dört uçlu parıltı ve halka büyür, hızla söner.
	local since = time - open
	local flash = if cast.Ultimate then 0.4 else 0.2
	local glow = if since < 0 then 0 else math.sin(math.pi * math.clamp(since / flash, 0, 1) ^ 0.6)
	local camera = workspace.CurrentCamera
	local toward = if camera then camera.CFrame.Position - eye.Position else -Vector3.zAxis
	local billboard = CFrame.lookAt(eye.Position + toward.Unit * 0.35, eye.Position + toward)
	local size = (if cast.Ultimate then 5.5 else 3.6) * glow
	local shown = glow > 0.04
	if cast.Star then
		n += 1
		parts[n] = cast.Star.Part
		cframes[n] = if shown
			then place(cast.Star, billboard * CFrame.Angles(0, 0, 0.3), Vector3.new(size, size * 0.7, 2))
			else park
	end
	if cast.Iris then
		n += 1
		parts[n] = cast.Iris.Part
		cframes[n] = if shown
			then place(
				cast.Iris,
				billboard * CFrame.Angles(math.pi / 2, 0, 0),
				Vector3.new(size * 0.42, 2, size * 0.42)
			)
			else park
	end
	-- Bakış: gözden alevin çıkacağı yere anlık çizgi.
	local seen = since >= 0 and since < GAZE_TIME and cast.Reach > 1
	local spot = (CFrame.new(cast.Root.Position) * CFrame.Angles(0, cast.Yaw, 0) * CFrame.new(0, -1.5, -cast.Reach)).Position
	for k, part in cast.Gaze do
		n += 1
		parts[n] = part
		if not seen then
			cframes[n] = park
			continue
		end
		local thin = (if k == 1 then 0.07 else 0.2) * (1 - since / GAZE_TIME)
		SoulVfxKit.Fit(part, Vector3.new(thin, thin, (spot - eye.Position).Magnitude))
		part.Transparency = if k == 1 then 0 else 0.4
		cframes[n] = CFrame.lookAt((eye.Position + spot) / 2, spot)
	end
	return n
end

-- Kara alev -----------------------------------------------------------------------------------------
local function freeFire(index: number)
	local fire = fires[index]
	for _, tongue in fire.Tongues do
		SoulMesh.Give(tongue.Shot)
	end
	SoulMesh.Give(fire.Soot)
	for _, crow in fire.Crows do
		SoulMesh.Give(crow.Shot)
	end
	fires[index] = fires[#fires]
	fires[#fires] = nil
end

-- ground: alevin yeri, radius: yanan alan ya da yanan düşmanın boyu. Aynı yerde yeniden çağrılınca alev sürer.
function CrowNinjaVFX.Flame(now: number, ground: Vector3, radius: number)
	local big = radius >= BIG
	for _, fire in fires do
		local distance = (fire.Goal - ground).Magnitude
		if (fire.Radius >= BIG) == big and distance < (if big then 0.5 else FOLLOW) then
			fire.Goal, fire.Last = ground, now
			return
		end
	end
	if #fires >= MAX_FIRES then
		return
	end
	-- Alan, göz parladığı anda tutuşur.
	local fire: Fire = {
		Ground = ground,
		Goal = ground,
		Radius = radius,
		Start = now + (if big then CrowNinjaPose.SkillOpen else 0),
		Last = now,
		Tongues = {},
		Soot = SoulMesh.Take("Puddle", VOID, true),
		Crows = {},
		NextPuff = 0,
		Lit = false,
	}
	for site = 1, if big then SITES else 1 do
		local middle = site == 1
		local angle = site * 2 * math.pi / (SITES - 1)
		local at = if middle then Vector3.zero else Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius * OUTER
		local tall = if not big then radius * 2.6 elseif middle then 11 else random:NextNumber(6, 8.5)
		local wide = if not big then radius * 1.9 elseif middle then 11 else random:NextNumber(8, 9.5)
		local period = random:NextNumber(0.6, 0.85)
		-- İki kara kütle nöbetleşe parlar, aralarında daha seyrek, kül rengi teller.
		for k = 1, 3 do
			local shot = if k <= 2
				then SoulMesh.Take(if k == 1 then "BlazeA" else "BlazeB", VOID, true)
				else SoulMesh.Take("BlazeCore", ASH, true)
			if shot == nil then
				continue
			end
			table.insert(fire.Tongues, {
				Shot = shot,
				At = at,
				Tall = tall * (if k <= 2 then 1 else 1.12),
				Wide = wide * (if k <= 2 then 1 else 1.12),
				Period = period * (if k <= 2 then 1 else 0.8),
				Phase = (site * 0.37 + k * 0.5) % 1,
			})
		end
	end
	if big then
		for _ = 1, BURST do
			table.insert(fire.Crows, newCrow(random:NextNumber(2, 3)))
		end
	end
	table.insert(fires, fire)
end

local function renderFire(
	fire: Fire,
	now: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local age = now - fire.Start
	local big = fire.Radius >= BIG
	fire.Ground = fire.Ground:Lerp(fire.Goal, 0.2)
	local grow = ease(age / GROW_TIME, 2.5)
	local power = grow * (1 - math.clamp((now - fire.Last - REFRESH + FADE_TIME) / FADE_TIME, 0, 1))
	if age >= 0 and not fire.Lit then
		fire.Lit = true
		if big then
			emit(plumes, fire.Ground + UP * 2, 14)
			SoulVfxKit.Shake(fire.Ground, SHAKE_FLAME, SHAKE_RANGE)
		end
	end
	if age >= 0 and now >= fire.NextPuff then
		fire.NextPuff = now + (if big then PUFF_EVERY else PUFF_EVERY * 3)
		local angle, out = random:NextNumber(0, 6.28), math.sqrt(random:NextNumber()) * fire.Radius * 0.8
		local spot = fire.Ground + Vector3.new(math.cos(angle) * out, if big then 2.5 else 1, math.sin(angle) * out)
		emit(smoke, spot, 1)
	end
	for _, tongue in fire.Tongues do
		n += 1
		parts[n] = tongue.Shot.Part
		if age <= 0 or power <= 0.04 then
			cframes[n] = park
			continue
		end
		-- Her kütle dipten yükselip yukarı akar, incelir; yeniden doğarken başka yöne bakar.
		local cycle = age / tongue.Period + tongue.Phase
		local life = cycle % 1
		local tall = tongue.Tall * (0.35 + 0.75 * ease(life, 1.8)) * power
		local wide = tongue.Wide * (1 - 0.35 * life * life) * (0.3 + 0.7 * power)
		cframes[n] = place(
			tongue.Shot,
			CFrame.new(fire.Ground + tongue.At * (0.4 + 0.6 * grow) + UP * (1.6 * life * life * power - 0.2))
				* CFrame.Angles(0, math.floor(cycle) * 2.4 + tongue.Phase * 6.28 + life * 0.5, 0),
			Vector3.new(wide, tall, wide)
		)
	end
	-- Kargalar alevin içinden dışarı döne döne fırlar.
	for k, crow in fire.Crows do
		local share = age / BURST_TIME - 0.05 * k
		local function at(value: number): Vector3
			local angle, away = k * 1.05 + 2.2 * value, 2 + 13 * value
			return fire.Ground + Vector3.new(math.cos(angle) * away, 3 + 9 * value, math.sin(angle) * away)
		end
		local shown = share > 0 and share < 1
		local here = at(share)
		local size = if shown then math.min(share * 6, 1, (1 - share) * 4) else 0
		n = renderCrow(crow, CFrame.lookAt(here, at(share + 0.03)), size, now, parts, cframes, n, park)
	end
	local soot = fire.Soot
	if soot then
		n += 1
		parts[n] = soot.Part
		if age <= 0 or power <= 0.04 then
			cframes[n] = park
		else
			soot.Part.Transparency = 1 - 0.8 * power
			local wide = fire.Radius * 2.25 * (0.5 + 0.5 * grow)
			cframes[n] = place(soot, CFrame.new(fire.Ground + UP * 0.03), Vector3.new(wide, 1.5, wide))
		end
	end
	return n
end

-- Yerdeki göz ---------------------------------------------------------------------------------------
-- wide: alanın çapının katı, tall: şeklin Y katı, spin: derece/sn, delay: sn, clear: saydamlık.
local function addDisc(
	discs: { Disc },
	kind: SoulMesh.Kind,
	color: Color3,
	neon: boolean,
	wide: number,
	tall: number,
	lift: number,
	spin: number,
	delay: number,
	clear: number
)
	local shot = SoulMesh.Take(kind, color, neon)
	if shot then
		table.insert(
			discs,
			{ Shot = shot, Wide = wide, Tall = tall, Lift = lift, Spin = math.rad(spin), Delay = delay, Clear = clear }
		)
	end
end

local function freeDiscs(discs: { Disc })
	for _, disc in discs do
		SoulMesh.Give(disc.Shot)
	end
end

local function renderDiscs(
	discs: { Disc },
	ground: Vector3,
	across: number,
	age: number,
	fade: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	for _, disc in discs do
		n += 1
		parts[n] = disc.Shot.Part
		local grow = ease((age - disc.Delay) / OPEN_TIME, 2.8) * fade
		if age <= disc.Delay or grow <= 0.03 then
			cframes[n] = park
			continue
		end
		disc.Shot.Part.Transparency = 1 - (1 - disc.Clear) * fade
		local wide = across * disc.Wide * grow * (1 + 0.012 * math.sin(age * 2.6))
		cframes[n] = place(
			disc.Shot,
			CFrame.new(ground + UP * disc.Lift) * CFrame.Angles(0, age * disc.Spin, 0),
			Vector3.new(wide, disc.Tall * (if disc.Shot.Kind == "Wall" then grow else 1), wide)
		)
	end
	return n
end

local function freeMoon(index: number)
	local moon = moons[index]
	freeDiscs(moon.Discs)
	for _, flyer in moon.Flyers do
		SoulMesh.Give(flyer.Crow.Shot)
	end
	for _, leaf in moon.Leaves do
		SoulMesh.Give(leaf.Shot)
	end
	table.remove(moons, index)
end

-- ground: alanın ortası. Aynı yerde yeniden çağrılınca alan sürer.
function CrowNinjaVFX.Moon(now: number, ground: Vector3, radius: number)
	for _, moon in moons do
		if (moon.Ground - ground).Magnitude < 1 then
			moon.Last = now
			return
		end
	end
	if #moons >= CASTERS then
		return
	end
	local moon: Moon = {
		Ground = ground,
		Radius = radius,
		Start = now + CrowNinjaPose.UltimateOpen - 0.05,
		Last = now,
		Discs = {},
		Flyers = {},
		Leaves = {},
	}
	local discs = moon.Discs
	-- Alttan üste: kara kontur, kızıl çizgi. Oraklar halkaların tersine döner.
	addDisc(discs, "Ring", BLACK, false, 0.985, 4, 0.1, 39, 0.12, 0)
	addDisc(discs, "Ring", CRIMSON, true, 0.955, 6, 0.14, 39, 0.12, 0)
	addDisc(discs, "SigilEdge", BLACK, false, 0.9, 18, 0.12, -53, 0.06, 0)
	addDisc(discs, "Sigil", CRIMSON, true, 0.9, 24, 0.18, -53, 0.06, 0)
	addDisc(discs, "Puddle", BLACK, false, 0.17, 3, 0.1, 66, 0, 0)
	addDisc(discs, "Ring", CRIMSON, true, 0.21, 10, 0.2, 66, 0, 0)
	addDisc(discs, "Wall", BLOOD, true, 1.02, 7.5, -0.2, 16, 0.12, 0.35)
	addDisc(discs, "Wall", CRIMSON, true, 1, 4.6, -0.2, -22, 0.12, 0.3)
	for k = 1, FLYERS do
		table.insert(moon.Flyers, {
			Crow = newCrow(random:NextNumber(1.8, 3)),
			Radius = radius * random:NextNumber(0.2, 0.92),
			Height = random:NextNumber(5, 14),
			Speed = random:NextNumber(0.8, 1.4) * (if k % 5 == 0 then -1 else 1),
			Angle = 2.4 * k,
		})
	end
	for k = 1, LEAVES do
		local shot = SoulMesh.Take("Feather", CRIMSON, true)
		if shot then
			table.insert(moon.Leaves, {
				Shot = shot,
				Radius = radius * random:NextNumber(0.1, 0.85),
				Height = random:NextNumber(1.5, 9),
				Speed = random:NextNumber(0.4, 0.8),
				Angle = 2.4 * k + 1,
			})
		end
	end
	table.insert(moons, moon)
end

local function renderMoon(
	moon: Moon,
	now: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local age = now - moon.Start
	local fade = 1 - math.clamp((now - moon.Last - REFRESH + FADE_TIME) / FADE_TIME, 0, 1)
	n = renderDiscs(moon.Discs, moon.Ground, 2 * moon.Radius, age, fade, parts, cframes, n, park)
	-- Kargalar ortadan fışkırır, alanın üstünde döner; sonunda dağılırlar.
	local burst = ease(age / 0.7, 2.2)
	for _, flyer in moon.Flyers do
		local angle = flyer.Angle + age * flyer.Speed
		local away = flyer.Radius * burst + 14 * (1 - fade)
		local wave = 1.1 * math.sin(age * 2.2 + flyer.Angle * 3)
		local spot = moon.Ground
			+ Vector3.new(math.cos(angle) * away, 2 + flyer.Height * burst + wave, math.sin(angle) * away)
		local sign = math.sign(flyer.Speed)
		local ahead = Vector3.new(-math.sin(angle) * sign, 0, math.cos(angle) * sign)
			+ Vector3.new(math.cos(angle), 0.6, math.sin(angle)) * 1.5 * (1 - burst)
		n = renderCrow(
			flyer.Crow,
			CFrame.lookAt(spot, spot + ahead) * CFrame.Angles(0, 0, -0.35 * sign),
			if age > 0 then math.min(age * 6, 1) * fade else 0,
			now,
			parts,
			cframes,
			n,
			park
		)
	end
	-- Kızıl tüyler süzülürken kendi çevresinde döner.
	for _, leaf in moon.Leaves do
		n += 1
		parts[n] = leaf.Shot.Part
		if age <= 0 or fade <= 0.05 then
			cframes[n] = park
			continue
		end
		local angle, away = leaf.Angle + age * leaf.Speed, leaf.Radius * burst
		local spin = age * 2.4 + leaf.Angle * 5
		cframes[n] = place(
			leaf.Shot,
			CFrame.new(
				moon.Ground
					+ Vector3.new(
						math.cos(angle) * away,
						leaf.Height * burst + math.sin(spin) * 0.6,
						math.sin(angle) * away
					)
			) * CFrame.Angles(spin, spin * 0.7, 0.8),
			Vector3.one * 1.7 * fade
		)
	end
	return n
end

local function freeSeal(index: number)
	freeDiscs(seals[index].Discs)
	seals[index] = seals[#seals]
	seals[#seals] = nil
end

-- Donan düşmanın altındaki mühür; içinde durduğu alan sönünce söner.
function CrowNinjaVFX.Seal(now: number, ground: Vector3, radius: number)
	if #seals >= SEALS then
		return
	end
	local seal: Seal = { Ground = ground, Radius = radius, Start = now + CrowNinjaPose.UltimateOpen, Discs = {} }
	addDisc(seal.Discs, "Ring", CRIMSON, true, 1, 9, 0.26, 40, 0, 0)
	addDisc(seal.Discs, "Sigil", CRIMSON, true, 0.95, 14, 0.24, -70, 0.05, 0)
	table.insert(seals, seal)
end

-- Mührün içinde durduğu alanın parlaklığı; alan yoksa 0.
local function sealFade(seal: Seal, now: number): number
	local best = if now - seal.Start < SEAL_WAIT then 1 else 0
	for _, moon in moons do
		if (moon.Ground - seal.Ground).Magnitude <= moon.Radius + 4 then
			best = math.max(best, 1 - math.clamp((now - moon.Last - REFRESH + FADE_TIME) / FADE_TIME, 0, 1))
		end
	end
	return best
end

-- Parçaları ve yerlerini listelere ekler, yeni uzunluğu döner. park: görünmeyen parçanın yeri.
function CrowNinjaVFX.Render(now: number, parts: { BasePart }, cframes: { CFrame }, n: number, park: CFrame): number
	clock = now
	for index = #casts, 1, -1 do
		local cast = casts[index]
		local humanoid = cast.Character:FindFirstChildOfClass("Humanoid")
		local dead = humanoid ~= nil and humanoid.Health <= 0
		local last = if cast.Ultimate then CrowNinjaPose.UltimateTime else CrowNinjaPose.SkillTime
		if cast.Root.Parent == nil or dead or now - cast.Start >= last then
			finish(index)
		else
			n = renderCast(cast, now, parts, cframes, n, park)
		end
	end
	for index = #fires, 1, -1 do
		if now - fires[index].Last >= REFRESH then
			freeFire(index)
		else
			n = renderFire(fires[index], now, parts, cframes, n, park)
		end
	end
	for index = #moons, 1, -1 do
		if now - moons[index].Last >= REFRESH then
			freeMoon(index)
		else
			n = renderMoon(moons[index], now, parts, cframes, n, park)
		end
	end
	for index = #seals, 1, -1 do
		local seal = seals[index]
		local fade = sealFade(seal, now)
		if fade <= 0.02 then
			freeSeal(index)
		else
			n = renderDiscs(seal.Discs, seal.Ground, 2 * seal.Radius, now - seal.Start, fade, parts, cframes, n, park)
		end
	end
	return n
end

local function newEmitter(name: string): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Enabled = false
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.Parent = anchor
	return emitter
end

function CrowNinjaVFX.Init(parent: Instance, park: CFrame)
	SoulVfxKit.FillProps(blades, "CrowTanto", CASTERS, parent, park)
	anchor = Instance.new("Part")
	anchor.Name = "Emitter"
	anchor.Size = Vector3.one
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CFrame = park
	ModelTemplate.QuietPart(anchor)
	anchor.Parent = parent
	smoke = newEmitter("Smoke")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(BLACK)
	smoke.Size = NumberSequence.new(2, 5)
	smoke.Transparency = NumberSequence.new(0.45, 1)
	smoke.Lifetime = NumberRange.new(0.7, 1.2)
	smoke.Speed = NumberRange.new(1, 3)
	smoke.Acceleration = Vector3.new(0, 7, 0)
	smoke.RotSpeed = NumberRange.new(-50, 50)
	cinders = newEmitter("Cinders")
	cinders.Color = ColorSequence.new(GLOW, BLOOD)
	cinders.LightEmission = 1
	cinders.Size = NumberSequence.new(0.45, 0)
	cinders.Lifetime = NumberRange.new(0.5, 1.1)
	cinders.Speed = NumberRange.new(3, 9)
	cinders.Drag = 2
	cinders.Acceleration = Vector3.new(0, 12, 0)
	plumes = newEmitter("Plumes")
	plumes.Color = ColorSequence.new(BLACK)
	plumes.Size = NumberSequence.new(0.6, 0.2)
	plumes.Lifetime = NumberRange.new(0.6, 1.2)
	plumes.Speed = NumberRange.new(8, 18)
	plumes.Drag = 4
	plumes.Acceleration = Vector3.new(0, -8, 0)
	plumes.RotSpeed = NumberRange.new(-240, 240)
	SoulMesh.Reserve("BlazeA", 2 * SITES + 18)
	SoulMesh.Reserve("BlazeB", 2 * SITES + 18)
	SoulMesh.Reserve("BlazeCore", 2 * SITES + 18)
	SoulMesh.Reserve("Puddle", MAX_FIRES + CASTERS)
	SoulMesh.Reserve("Ring", 3 * 3 + 2 * CASTERS + SEALS)
	SoulMesh.Reserve("Star", CASTERS)
	SoulMesh.Reserve("Bird", 2 * FLYERS + 2 * BURST)
	SoulMesh.Reserve("Feather", 2 * LEAVES)
	SoulMesh.Reserve("Sigil", 3 + SEALS)
	SoulMesh.Reserve("SigilEdge", 3)
	SoulMesh.Reserve("Wall", 2 * 3)
	RunService.PreSimulation:Connect(applyPoses)
end

return CrowNinjaVFX
