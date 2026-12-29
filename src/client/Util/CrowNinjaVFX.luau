--!strict
-- Crow Ninja'nın Q ve ulti görselleri (sadece istemci, hasar yok; tasarım: Osman'ın CrowNinja.zip'i ve alev örneği):
--   * Cast ("CrowCast" / "CrowMoonCast", bir kez, oyuncuya bağlı): karakter Util/CrowNinjaPose hareketini oynar, sol elinde
--     kısa kılıç (assets/SoulWeapons/CrowTanto) belirir, gözü parlar. Q'da gözden aleve anlık bir bakış çizgisi uzanır.
--   * Flame ("BlackFlame", sunucu alev sürdükçe yeniler): bakılan yerde bir anda parlayan kara alev. Gövdesi ve dilleri
--     sürekli yukarı akan parçacıklar, içinde mürekkep gibi teller; içinden kargalar fırlar. Büyük yarıçap yanan alan,
--     küçük yarıçap yanan düşmandır (düşmanı izler).
--   * Moon ("RedMoon", sunucu ulti sürdükçe yeniler): dosyadaki sahne; modeller Util/CrowNinjaShapes, kargaların ve kızıl
--     tüylerin uçuşu Util/CrowNinjaFlight. Yerde açılan dev göz, ters yönlere dönen katmanlar, kenarda dalgalı kızıl duvar.
--   * Seal ("CrowSeal", ultide donan düşman başına bir kez): düşmanın altında küçük mühür, alanla birlikte söner.
-- Şekiller Util/SoulMesh'ten; yerlerini ProjectileRenderer'ın kare döngüsü taşır (Render).
local RunService = game:GetService("RunService")

local CrowNinjaFlight = require(script.Parent.CrowNinjaFlight)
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
	Gaze: { BasePart }, -- bakış çizgisi: parlak öz, kızıl dış
	Opened: boolean,
}
type Tongue = { Shot: Shot, At: Vector3, Tall: number, Wide: number, Period: number, Phase: number }
type Blaze = { Anchor: BasePart, Emitters: { ParticleEmitter } } -- yanan alanın parçacıkları
type Fire = {
	Ground: Vector3,
	Goal: Vector3,
	Radius: number,
	Start: number,
	Last: number, -- son yenileme
	Tongues: { Tongue },
	Soot: Shot?,
	Crows: { Crow },
	Blaze: Blaze?,
	NextPuff: number,
	Lit: boolean,
}
-- Uçan karga ya da tüy: Spots örnek yerleri (alan birimi), Yaws yönleri (derece; tüyde boş).
type Path = { From: number, Size: number, Pitch: number, Roll: number, Spots: { Vector3 }, Yaws: { number } }
type Flyer = { Shot: Shot, Path: Path, Phase: number }
type Disc = { Shot: Shot, Wide: number, Tall: number, Lift: number, Spin: number, Delay: number, Clear: number }
type Moon = {
	Ground: Vector3,
	Radius: number,
	Start: number,
	Last: number,
	Discs: { Disc }, -- yerdeki göz ve duvar
	Crows: { Flyer },
	Quills: { Flyer },
}
type Seal = { Ground: Vector3, Radius: number, Start: number, Discs: { Disc } }

local BLACK = Color3.fromRGB(12, 9, 14)
local CRIMSON, BLOOD = Color3.fromRGB(226, 32, 44), Color3.fromRGB(130, 10, 26)
local GLOW, WHITE = Color3.fromRGB(255, 120, 96), Color3.fromRGB(255, 236, 240)
local SWIRL, MIST = Color3.fromRGB(214, 8, 24), Color3.fromRGB(226, 10, 28)
-- Alev Neon malzemeyle çizilir: ışık almaz, mürekkep gibi düz siyah kalır.
local VOID, ASH = Color3.fromRGB(2, 2, 3), Color3.fromRGB(20, 21, 26)

local CASTERS = 4
local MOONS = 2 -- aynı anda çizilen ulti alanı
local MOON_KINDS: { SoulMesh.Kind } =
	{ "EyePupil", "EyePupilDark", "EyeArms", "EyeArmsDark", "EyeOuter", "EyeOuterDark", "MistLow", "MistHigh" }
local SITES, OUTER = 7, 0.6 -- yanan alandaki alev kütlesi (biri ortada), diğerlerinin uzaklığı (yarıçapın katı)
local MAX_FIRES = 28
local UNIT = 14.5 -- alanın yarıçapı, dosyadaki birimle
local HEIGHT = 2.1 -- stud; dosyadaki bir birimin boyu (karakterin boyuna göre)
local BURST = 6 -- alevden fırlayan karga
local SEALS, SEAL_UNIT = 24, 0.84 -- mühür sayısı, modelin yarıçapı
local BIG = 5 -- stud; bu yarıçaptan büyük alev alandır
-- sn; yenilenmeyen alev ve alan bu sürede söner. Sunucu 0.3 sn'de bir yeniler: REFRESH - FADE_TIME ondan belirgin
-- büyük kalmalı, yoksa efekt her yenilemede sönüp parlar.
local REFRESH = 0.85
local GROW_TIME, FADE_TIME = 0.16, 0.3 -- sn
local FOLLOW = 3.5 -- stud; yanan düşmanın efekti bu kadar yakınındakiyle aynı sayılır
local GRIP = CFrame.Angles(math.rad(-105), 0, 0) -- kılıç yumruğun üstünden dik çıkar
local R6_HAND = CFrame.new(0, -1.02, 0)
local UP = Vector3.yAxis
local EYE = CFrame.new(0.24, 0.12, -0.62) -- başta sağ göz (baş boyunun katı)
local GAZE_TIME = 0.12 -- sn; bakış çizgisi
local BURST_TIME = 1 -- sn; alevden çıkan kargaların uçuşu
local OPEN_TIME = 0.3 -- sn; yerdeki gözün açılması
local FIELDS = 3 -- aynı anda parçacıklı yanan alan
local SEAL_WAIT = 0.6 -- sn; alan gelmeden mührün ömrü
local PUFF_EVERY, MOB_PUFF_EVERY = 0.16, 0.07 -- sn; dumanın ve yanan düşmandaki alevin aralığı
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
local blazes: { Blaze } = {}
local licks: ParticleEmitter
local crowPaths: { Path } = {}
local quillPaths: { Path } = {}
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
	return { Shot = SoulMesh.Take("Crow", BLACK, false), Phase = random:NextNumber(0, 6.28), Size = size }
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
	-- Kanat çırpma: şeklin yüksekliği değişir (dosyadaki gibi).
	local beat = 0.5 + 0.5 * math.sin(now * 14 + crow.Phase)
	local scale = size * crow.Size
	cframes[n] = place(shot, frame, Vector3.new(scale, scale * (0.5 + 1.1 * beat), scale))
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
		Star = SoulMesh.Take("Flash", CRIMSON, true),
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
	local size = (if cast.Ultimate then 3.6 else 2.4) * glow
	local shown = glow > 0.04
	if cast.Star then
		n += 1
		parts[n] = cast.Star.Part
		cframes[n] = if shown
			then place(
				cast.Star,
				billboard * CFrame.Angles(math.pi / 2, 0, 0) * CFrame.Angles(0, since * 9, 0),
				Vector3.one * size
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
	if fire.Blaze then
		for _, emitter in fire.Blaze.Emitters do
			emitter.Enabled = false
		end
		table.insert(blazes, fire.Blaze)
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
		Blaze = if big then table.remove(blazes) else nil,
		NextPuff = 0,
		Lit = false,
	}
	for site = 1, if big then SITES else 1 do
		local middle = site == 1
		local angle = site * 2 * math.pi / (SITES - 1)
		local at = if middle then Vector3.zero else Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius * OUTER
		local tall = if not big then radius * 2.2 elseif middle then 9.5 else random:NextNumber(5.5, 7.5)
		local wide = if not big then radius * 1.6 elseif middle then 9 else random:NextNumber(6.5, 8)
		local period = random:NextNumber(0.6, 0.85)
		-- İki tel demeti nöbetleşe yükselir.
		for k = 1, 2 do
			local shot = SoulMesh.Take("Blaze", if k == 1 then VOID else ASH, true)
			if shot then
				table.insert(fire.Tongues, {
					Shot = shot,
					At = at,
					Tall = tall,
					Wide = wide,
					Period = period,
					Phase = (site * 0.37 + k * 0.5) % 1,
				})
			end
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
			if fire.Blaze then
				fire.Blaze.Anchor.CFrame = CFrame.new(fire.Ground + UP * 0.4)
				fire.Blaze.Anchor.Size = Vector3.new(fire.Radius * 1.7, 0.8, fire.Radius * 1.7)
				for _, emitter in fire.Blaze.Emitters do
					emitter.Enabled = true
					emitter:Emit(emitter.Rate * 0.25)
				end
			end
		end
	end
	if age >= 0 and now >= fire.NextPuff then
		fire.NextPuff = now + (if big then PUFF_EVERY else MOB_PUFF_EVERY)
		if big then
			local angle, out = random:NextNumber(0, 6.28), math.sqrt(random:NextNumber()) * fire.Radius * 0.8
			emit(smoke, fire.Ground + Vector3.new(math.cos(angle) * out, 5, math.sin(angle) * out), 1)
		else
			emit(licks, fire.Ground + Vector3.new(random:NextNumber(-0.7, 0.7), 0.6, random:NextNumber(-0.7, 0.7)), 2)
		end
	end
	-- Alev sürdükçe parçacık akar, sönerken yenisi çıkmaz.
	if fire.Blaze and age >= 0 then
		local burning = now - fire.Last <= REFRESH - FADE_TIME
		for _, emitter in fire.Blaze.Emitters do
			if emitter.Enabled ~= burning then
				emitter.Enabled = burning
			end
		end
	end
	for _, tongue in fire.Tongues do
		n += 1
		parts[n] = tongue.Shot.Part
		if age <= 0 or power <= 0.04 then
			cframes[n] = park
			continue
		end
		-- Her demet yerden yükselir, boyu değişmeden yukarı akar ve saydamlaşıp kaybolur; yeniden doğarken başka yöne bakar.
		local cycle = age / tongue.Period + tongue.Phase
		local life = cycle % 1
		local tall, wide = tongue.Tall * power, tongue.Wide * (0.3 + 0.7 * power)
		local lift = tall * (0.45 * life - 0.7 * (1 - math.min(life / 0.35, 1)) ^ 2) - 0.2
		tongue.Shot.Part.Transparency = math.clamp((life - 0.6) / 0.4, 0, 1)
		cframes[n] = place(
			tongue.Shot,
			CFrame.new(fire.Ground + tongue.At * (0.4 + 0.6 * grow) + UP * lift)
				* CFrame.Angles(0, math.floor(cycle) * 2.4 + tongue.Phase * 6.28 + life * 0.4, 0),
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
-- wide, tall: şeklin XZ ve Y katı, spin: derece/sn, delay: sn, clear: saydamlık.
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
	scale: number,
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
		local wide = scale * disc.Wide * grow
		cframes[n] = place(
			disc.Shot,
			CFrame.new(ground + UP * disc.Lift) * CFrame.Angles(0, age * disc.Spin, 0),
			Vector3.new(wide, disc.Tall * grow, wide)
		)
	end
	return n
end

local function freeMoon(index: number)
	local moon = moons[index]
	freeDiscs(moon.Discs)
	for _, list in { moon.Crows, moon.Quills } do
		for _, flyer in list do
			SoulMesh.Give(flyer.Shot)
		end
	end
	table.remove(moons, index)
end

local function takeFlyers(kind: SoulMesh.Kind, color: Color3, neon: boolean, paths: { Path }): { Flyer }
	local list = {}
	for _, path in paths do
		local shot = SoulMesh.Take(kind, color, neon)
		if shot then
			table.insert(list, { Shot = shot, Path = path, Phase = random:NextNumber(0, 6.28) })
		end
	end
	return list
end

-- ground: alanın ortası. Aynı yerde yeniden çağrılınca alan sürer.
function CrowNinjaVFX.Moon(now: number, ground: Vector3, radius: number)
	for _, moon in moons do
		if (moon.Ground - ground).Magnitude < 1 then
			moon.Last = now
			return
		end
	end
	if #moons >= MOONS then
		return
	end
	local moon: Moon = {
		Ground = ground,
		Radius = radius,
		Start = now,
		Last = now,
		Discs = {},
		Crows = takeFlyers("Crow", BLACK, false, crowPaths),
		Quills = takeFlyers("Quill", SWIRL, true, quillPaths),
	}
	local discs = moon.Discs
	-- Açılış anları ve dönüş hızları dosyadaki gibi: göz bebeği, kollar (ters yöne), dış halka, duvar.
	for k, name in { "EyePupil", "EyeArms", "EyeOuter" } do
		local spin, delay = ({ 66, -53, 39 })[k], ({ 0.34, 0.4, 0.47 })[k]
		local lift = 0.12 - 0.02 * k
		addDisc(discs, (name .. "Dark") :: SoulMesh.Kind, VOID, true, 1, HEIGHT, lift, spin, delay, 0)
		addDisc(discs, name :: SoulMesh.Kind, SWIRL, true, 1, HEIGHT, lift, spin, delay, 0)
	end
	addDisc(discs, "MistLow", MIST, true, 1, HEIGHT, 0, -16, 0.37, 0.3)
	addDisc(discs, "MistHigh", BLOOD, true, 1, HEIGHT, 0, -16, 0.37, 0.4)
	table.insert(moons, moon)
end

-- Uçuşun time anındaki yeri (örnekler arasında yumuşak) ve örnek payı.
local function pathAt(path: Path, time: number): (Vector3, number, number)
	local spots = path.Spots
	local step =
		math.clamp((time * CrowNinjaFlight.Rate - CrowNinjaFlight.First) / CrowNinjaFlight.Step, 0, #spots - 1.001)
	local k = math.floor(step) + 1
	local s = step - (k - 1)
	local a, b = spots[k], spots[k + 1]
	local before, after = spots[math.max(k - 1, 1)], spots[math.min(k + 2, #spots)]
	local tangentA, tangentB = (b - before) / 2, (after - a) / 2
	local s2, s3 = s * s, s * s * s
	return a * (2 * s3 - 3 * s2 + 1) + tangentA * (s3 - 2 * s2 + s) + b * (3 * s2 - 2 * s3) + tangentB * (s3 - s2), k, s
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
	local scale = moon.Radius / UNIT
	n = renderDiscs(moon.Discs, moon.Ground, scale, age, fade, parts, cframes, n, park)
	local stretch = Vector3.new(scale, HEIGHT, scale)
	for _, flyer in moon.Crows do
		n += 1
		parts[n] = flyer.Shot.Part
		local path = flyer.Path
		local size = path.Size * HEIGHT * math.clamp((age - path.From) * 8, 0, 1) * fade
		if size <= 0.05 then
			cframes[n] = park
			continue
		end
		local spot, k, s = pathAt(path, age)
		local yaw = path.Yaws[k] + (path.Yaws[k + 1] - path.Yaws[k]) * s
		local beat = 0.55 + 0.45 * math.sin(age * 15 + flyer.Phase)
		cframes[n] = place(
			flyer.Shot,
			CFrame.new(moon.Ground + spot * stretch)
				* CFrame.Angles(0, math.rad(yaw), 0)
				* CFrame.Angles(0, 0, path.Roll)
				* CFrame.Angles(path.Pitch, 0, 0),
			Vector3.new(size, size * (0.5 + 1.2 * beat), size)
		)
	end
	-- Kızıl tüyler süzülürken kendi çevresinde döner.
	for _, flyer in moon.Quills do
		n += 1
		parts[n] = flyer.Shot.Part
		local path = flyer.Path
		local size = path.Size * HEIGHT * math.clamp((age - path.From) * 6, 0, 1) * fade
		if size <= 0.05 then
			cframes[n] = park
			continue
		end
		local spin = age * 3 + flyer.Phase
		cframes[n] = place(
			flyer.Shot,
			CFrame.new(moon.Ground + pathAt(path, age) * stretch) * CFrame.Angles(spin, spin * 0.8, spin * 0.6),
			Vector3.one * size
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
	addDisc(seal.Discs, "Seal", MIST, true, 1, 1, 0.75, 40, 0, 0)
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
			n = renderDiscs(
				seal.Discs,
				seal.Ground,
				seal.Radius / SEAL_UNIT,
				now - seal.Start,
				fade,
				parts,
				cframes,
				n,
				park
			)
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

-- Kara alev parçacığı: dipte açılır, yukarı akarken incelip sivrilir. thin: dikey uzama (0 yuvarlak).
local function flame(emitter: ParticleEmitter, size: number, slow: number, fast: number, thin: number)
	emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
	emitter.Color = ColorSequence.new(VOID)
	emitter.LightEmission = 0
	emitter.LightInfluence = 0
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size * 0.55, size * 0.15),
		NumberSequenceKeypoint.new(0.18, size, size * 0.25),
		NumberSequenceKeypoint.new(0.6, size * 0.55, size * 0.15),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Squash = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.3, thin * 0.6),
		NumberSequenceKeypoint.new(1, math.min(thin, 3)),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(0.12, 0),
		NumberSequenceKeypoint.new(0.6, 0.1),
		NumberSequenceKeypoint.new(1, 0.7),
	})
	emitter.Lifetime = NumberRange.new(0.45, 0.9)
	emitter.Speed = NumberRange.new(slow, fast)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.SpreadAngle = Vector2.new(7, 7)
	emitter.Acceleration = Vector3.new(0, 7, 0)
	emitter.Rotation = NumberRange.new(-14, 14)
	emitter.RotSpeed = NumberRange.new(-35, 35)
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
	licks = newEmitter("Licks")
	flame(licks, 1.5, 6, 10, 2)
	for _ = 1, FIELDS do
		local ground = Instance.new("Part")
		ground.Name = "BlackFlameField"
		ground.Transparency = 1
		ground.Anchored = true
		ground.CFrame = park
		ModelTemplate.QuietPart(ground)
		ground.Parent = parent
		local emitters = {}
		-- Gövde: geniş, yavaş, koyu; diller: ince, hızlı, sivri; kül: arkada soluk gri.
		for k = 1, 3 do
			local emitter = newEmitter(({ "Body", "Tongues", "Ash" })[k])
			emitter.Parent = ground
			emitter.Shape = Enum.ParticleEmitterShape.Disc -- silindir parçacıkları yana saçar
			emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
			if k == 1 then
				flame(emitter, 4.4, 5, 9, 1)
				emitter.Rate = 75
			elseif k == 2 then
				flame(emitter, 3, 8, 14, 2.4)
				emitter.Rate = 90
			else
				flame(emitter, 3.4, 9, 16, 1.4)
				emitter.Color = ColorSequence.new(ASH, Color3.fromRGB(38, 39, 47))
				emitter.ZOffset = -1.5
				emitter.Rate = 22
			end
			table.insert(emitters, emitter)
		end
		table.insert(blazes, { Anchor = ground, Emitters = emitters })
	end
	local function read(rows: { string }, crow: boolean): { Path }
		local paths = {}
		for _, row in rows do
			local values = string.split(row, ",")
			local function at(k: number): number
				return tonumber(values[k]) or 0
			end
			local first, step = if crow then 5 else 3, if crow then 4 else 3
			local path: Path = {
				From = at(1) / CrowNinjaFlight.Rate,
				Size = at(2) / 100,
				Pitch = if crow then -math.rad(at(3)) else 0,
				Roll = if crow then math.rad(at(4)) else 0,
				Spots = {},
				Yaws = {},
			}
			for k = first, #values, step do
				table.insert(path.Spots, Vector3.new(at(k), at(k + 1), at(k + 2)) / 100)
				if crow then
					table.insert(path.Yaws, at(k + 3))
				end
			end
			table.insert(paths, path)
		end
		return paths
	end
	crowPaths, quillPaths = read(CrowNinjaFlight.Crows, true), read(CrowNinjaFlight.Quills, false)
	SoulMesh.Reserve("Blaze", 2 * 2 * SITES + 36)
	SoulMesh.Reserve("Puddle", MAX_FIRES)
	SoulMesh.Reserve("Flash", CASTERS)
	SoulMesh.Reserve("Crow", #crowPaths + 4 * BURST)
	SoulMesh.Reserve("Quill", #quillPaths)
	SoulMesh.Reserve("Seal", SEALS)
	for _, kind in MOON_KINDS do
		SoulMesh.Reserve(kind, MOONS)
	end
	RunService.PreSimulation:Connect(applyPoses)
end

return CrowNinjaVFX
