--!strict
-- Crow Ninja'nın Q ve ulti görselleri (sadece istemci, hasar yok):
--   * Cast ("CrowCast" / "CrowMoonCast", bir kez, oyuncuya bağlı): karakter Util/CrowNinjaPose hareketini oynar, sol elinde
--     kısa kılıç (assets/SoulWeapons/CrowTanto) belirir, gözü kızıl parlar. Q'da bir karga aleve doğru uçar.
--   * Flame ("BlackFlame", sunucu alev sürdükçe yeniler): siyah alev dilleri, dipte kızıl kor. Büyük yarıçap yanan alan,
--     küçük yarıçap yanan düşmandır (düşmanı izler).
--   * Moon ("RedMoon", sunucu ulti sürdükçe yeniler): alanın gerisinde kızıl ay doğar, kargalar alanın üstünde döner, yerde
--     kızıl sınır çizgisi. Yenilenmeyince ay batar, kargalar dağılır.
-- Şekiller Util/SoulMesh'ten; yerlerini ProjectileRenderer'ın kare döngüsü taşır (Render).
local RunService = game:GetService("RunService")

local CrowNinjaPose = require(script.Parent.CrowNinjaPose)
local ModelTemplate = require(script.Parent.ModelTemplate)
local SkillPose = require(script.Parent.SkillPose)
local SoulMesh = require(script.Parent.SoulMesh)
local SoulVfxKit = require(script.Parent.SoulVfxKit)

type Shot = SoulMesh.Shot
type Crow = { Body: Shot?, Wings: { Shot }, Phase: number, Size: number }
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
	Eye: { BasePart }, -- parıltı, çizgi
	Crow: Crow?,
	Opened: boolean,
}
type Tongue = { Shot: Shot, At: Vector3, Tall: number, Wide: number, Period: number, Phase: number, Core: boolean }
type Fire = {
	Ground: Vector3,
	Goal: Vector3,
	Radius: number,
	Start: number,
	Last: number, -- son yenileme
	Tongues: { Tongue },
	Soot: Shot?,
	Rim: Shot?,
	NextPuff: number,
	Lit: boolean,
}
type Flyer = { Crow: Crow, Radius: number, Height: number, Speed: number, Angle: number }
type Moon = {
	Ground: Vector3,
	Radius: number,
	Start: number,
	Last: number,
	Away: Vector3, -- ayın yönü
	Disc: BasePart?,
	Halo: Shot?,
	Rim: Shot?,
	Flyers: { Flyer },
}

local BLACK, INK = Color3.fromRGB(12, 9, 14), Color3.fromRGB(26, 20, 30)
local CRIMSON, BLOOD = Color3.fromRGB(226, 32, 44), Color3.fromRGB(130, 10, 26)
local GLOW = Color3.fromRGB(255, 120, 96)

local CASTERS = 4
local FIELD_TONGUES, FIELD_CORES = 26, 10 -- yanan alandaki siyah dil ve dipteki kor
local MOB_TONGUES, MOB_CORES = 3, 1
local MAX_FIRES = 28
local FLYERS = 14 -- ulti başına karga
local BIG = 5 -- stud; bu yarıçaptan büyük alev alandır
local REFRESH = 0.5 -- sn; yenilenmeyen alev ve ay bu sürede söner
local GROW_TIME, FADE_TIME = 0.35, 0.3 -- sn
local FOLLOW = 3.5 -- stud; yanan düşmanın efekti bu kadar yakınındakiyle aynı sayılır
local GRIP = CFrame.Angles(math.rad(-105), 0, 0) -- kılıç yumruğun üstünden dik çıkar
local R6_HAND = CFrame.new(0, -1.02, 0)
local UP = Vector3.yAxis
local EYE = CFrame.new(0.24, 0.12, -0.62) -- başta sağ göz (baş boyunun katı)
local CROW_FLY = 0.24 -- sn; Q'daki karganın aleve uçuşu
local MOON_SIZE, MOON_BACK, MOON_HIGH, MOON_RISE = 17, 22, 13, 0.45 -- stud, stud, stud, sn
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
	local wings = {}
	for _, isLeft in { false, true } do
		local shot = SoulMesh.Take("CrowWing", INK, false, isLeft)
		if shot then
			table.insert(wings, shot)
		end
	end
	return {
		Body = SoulMesh.Take("CrowBody", BLACK, false),
		Wings = wings,
		Phase = random:NextNumber(0, 6.28),
		Size = size,
	}
end

local function freeCrow(crow: Crow)
	SoulMesh.Give(crow.Body)
	SoulMesh.GiveAll(crow.Wings)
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
	local scale = Vector3.one * size * crow.Size
	local shown = size > 0.05
	-- Kanatlar hızlı iner, yavaş kalkar.
	local beat = math.sin(now * 15 + crow.Phase)
	local lift = math.rad(8) + math.rad(33) * (beat * math.abs(beat) * 0.4 + beat * 0.6)
	if crow.Body then
		n += 1
		parts[n] = crow.Body.Part
		cframes[n] = if shown then place(crow.Body, frame, scale) else park
	end
	for _, wing in crow.Wings do
		n += 1
		parts[n] = wing.Part
		cframes[n] = if shown
			then place(wing, frame * CFrame.Angles(0, 0, if wing.Left then -lift else lift), scale * 1.25)
			else park
	end
	return n
end

-- Oyuncu --------------------------------------------------------------------------------------------
local function finish(index: number)
	local cast = casts[index]
	SkillPose.Restore(cast.Joints)
	if cast.Blade then
		SoulVfxKit.GiveProp(blades, cast.Blade)
	end
	for _, part in cast.Eye do
		SoulVfxKit.Give("Ball", part)
	end
	if cast.Crow then
		freeCrow(cast.Crow)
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
		Eye = {},
		Crow = if ultimate then nil else newCrow(2.6),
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
	for k = 1, 2 do
		local part = SoulVfxKit.Take("Ball", if k == 1 then GLOW else CRIMSON, true)
		if part then
			table.insert(cast.Eye, part)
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
	local last = if cast.Ultimate then CrowNinjaPose.UltimateTime else CrowNinjaPose.SkillTime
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
	-- Göz: açılınca parlar, yatay ince bir ışık çizgisi uzar, sonra söner.
	local since = time - open
	local glow = if since < 0 then 0 else (1 - math.clamp(since / (last - open), 0, 1)) ^ 0.7
	for k, part in cast.Eye do
		n += 1
		parts[n] = part
		if glow <= 0.04 then
			cframes[n] = park
			continue
		end
		local flare = 1 + 1.4 * math.exp(-since * 12)
		SoulVfxKit.Fit(part, Vector3.one * (if k == 1 then 0.14 else 0.24) * flare * glow)
		part.Transparency = if k == 1 then 0 else 0.45
		cframes[n] = eye
	end
	-- Karga elden kalkıp alevin çıkacağı yere dalar.
	local crow = cast.Crow
	if crow then
		local share = (time - 0.04) / CROW_FLY
		local base = CFrame.new(cast.Root.Position) * CFrame.Angles(0, cast.Yaw, 0)
		local function at(s: number): Vector3
			return (base * CFrame.new(1.2 * (1 - s), 1.4 + 9 * s * (1 - s) - 3.6 * s * s, -1 - (cast.Reach - 1) * s)).Position
		end
		local s = math.clamp(share, 0, 1)
		local size = if share <= 0 or share >= 1 then 0 else math.min(share * 6, 1)
		local here = at(s)
		n = renderCrow(crow, CFrame.lookAt(here, at(s + 0.02)), size, now, parts, cframes, n, park)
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
	SoulMesh.Give(fire.Rim)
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
	-- Alan, karga vardığında tutuşur.
	local fire: Fire = {
		Ground = ground,
		Goal = ground,
		Radius = radius,
		Start = now + (if big then CROW_FLY else 0),
		Last = now,
		Tongues = {},
		Soot = SoulMesh.Take("Puddle", BLACK, false),
		Rim = if big then SoulMesh.Take("Ring", BLOOD, true) else nil,
		NextPuff = 0,
		Lit = false,
	}
	local blacks, cores = if big then FIELD_TONGUES else MOB_TONGUES, if big then FIELD_CORES else MOB_CORES
	for k = 1, blacks + cores do
		local core = k > blacks
		local shot = SoulMesh.Take("Flame", if core then CRIMSON elseif k % 3 == 0 then INK else BLACK, core)
		if shot == nil then
			break
		end
		-- Ayçiçeği dizilimi: diller alana eşit dağılır; ortadakiler uzun.
		local order = if core then (k - blacks - 0.5) / cores else (k - 0.5) / blacks
		local out = math.sqrt(order) * (if core then 0.72 else 0.9)
		local angle = k * 2.4
		local tall = if big then 8.6 - 4.2 * out else radius * 2
		table.insert(fire.Tongues, {
			Shot = shot,
			At = Vector3.new(math.cos(angle), 0, math.sin(angle)) * out * radius * (if big then 1 else 0.7),
			Tall = tall * (if core then 0.68 else 1) * random:NextNumber(0.85, 1.15),
			Wide = (if big then 9 else radius * 2.4) * (if core then 0.8 else 1) * random:NextNumber(0.85, 1.15),
			Period = random:NextNumber(0.5, 0.85),
			Phase = random:NextNumber(0, 1),
			Core = core,
		})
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
			emit(cinders, fire.Ground + UP, 26)
			emit(plumes, fire.Ground + UP * 2, 9)
			SoulVfxKit.Shake(fire.Ground, SHAKE_FLAME, SHAKE_RANGE)
		end
	end
	if age >= 0 and now >= fire.NextPuff then
		fire.NextPuff = now + (if big then PUFF_EVERY else PUFF_EVERY * 3)
		local angle, out = random:NextNumber(0, 6.28), math.sqrt(random:NextNumber()) * fire.Radius * 0.8
		local spot = fire.Ground + Vector3.new(math.cos(angle) * out, if big then 2.5 else 1, math.sin(angle) * out)
		emit(smoke, spot, 1)
		emit(cinders, spot, if big then 2 else 1)
	end
	for _, tongue in fire.Tongues do
		n += 1
		parts[n] = tongue.Shot.Part
		if age <= 0 or power <= 0.04 then
			cframes[n] = park
			continue
		end
		-- Her dil yükselir, incelip kopar, dipten yeniden başlar.
		local life = (age / tongue.Period + tongue.Phase) % 1
		local tall = tongue.Tall * (0.45 + 0.75 * ease(life, 1.6)) * power
		local wide = tongue.Wide * math.sin(math.pi * math.min(life * 0.86 + 0.14, 1)) ^ 0.7 * (0.4 + 0.6 * power)
		local lick = 0.16 * math.sin(age * 5 + tongue.Phase * 9)
		cframes[n] = place(
			tongue.Shot,
			CFrame.new(fire.Ground + tongue.At * (0.35 + 0.65 * grow) + UP * (0.9 * life * life - 0.15))
				* CFrame.Angles(0, tongue.Phase * 6.28 + age * 1.1, 0)
				* CFrame.Angles(lick, 0, lick * 0.7),
			Vector3.new(wide, tall, wide)
		)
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
	local rim = fire.Rim
	if rim then
		n += 1
		parts[n] = rim.Part
		if age <= 0 or power <= 0.04 then
			cframes[n] = park
		else
			rim.Part.Transparency = 1 - 0.5 * power
			local wide = fire.Radius * 2 * grow * (1 + 0.012 * math.sin(age * 7))
			cframes[n] = place(rim, CFrame.new(fire.Ground + UP * 0.12), Vector3.new(wide, 5, wide))
		end
	end
	return n
end

-- Kızıl ay ------------------------------------------------------------------------------------------
local function freeMoon(index: number)
	local moon = moons[index]
	if moon.Disc then
		SoulVfxKit.Give("Ball", moon.Disc)
	end
	SoulMesh.Give(moon.Halo)
	SoulMesh.Give(moon.Rim)
	for _, flyer in moon.Flyers do
		freeCrow(flyer.Crow)
	end
	table.remove(moons, index)
end

-- ground: alanın ortası. Aynı yerde yeniden çağrılınca ay sürer.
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
	-- Ay kameranın baktığı yönde, alanın gerisinde doğar: ultiyi açan onu karakterinin arkasında görür.
	local camera = workspace.CurrentCamera
	local look = if camera then camera.CFrame.LookVector else -Vector3.zAxis
	local away = Vector3.new(look.X, 0, look.Z)
	local moon: Moon = {
		Ground = ground,
		Radius = radius,
		Start = now + CrowNinjaPose.UltimateOpen - 0.1,
		Last = now,
		Away = if away.Magnitude > 0.05 then away.Unit else -Vector3.zAxis,
		Disc = SoulVfxKit.Take("Ball", CRIMSON, true),
		Halo = SoulMesh.Take("Ring", BLOOD, true),
		Rim = SoulMesh.Take("Ring", CRIMSON, true),
		Flyers = {},
	}
	for k = 1, FLYERS do
		table.insert(moon.Flyers, {
			Crow = newCrow(random:NextNumber(1.8, 2.8)),
			Radius = radius * random:NextNumber(0.25, 0.85),
			Height = random:NextNumber(6, 14),
			Speed = random:NextNumber(0.9, 1.5) * (if k % 4 == 0 then -1 else 1),
			Angle = 6.28 * k / FLYERS,
		})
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
	local rise = ease(age / MOON_RISE, 2.5)
	local center = moon.Ground + moon.Away * MOON_BACK + UP * (MOON_HIGH * (0.2 + 0.8 * rise) - 5 * (1 - fade))
	local size = MOON_SIZE * (0.25 + 0.75 * rise) * fade
	local shown = age > 0 and size > 0.3
	if moon.Disc then
		n += 1
		parts[n] = moon.Disc
		if shown then
			SoulVfxKit.Fit(moon.Disc, Vector3.one * size)
		end
		cframes[n] = if shown then CFrame.new(center) else park
	end
	if moon.Halo then
		n += 1
		parts[n] = moon.Halo.Part
		if shown then
			moon.Halo.Part.Transparency = 0.45
			local wide = size * (1.34 + 0.03 * math.sin(age * 3))
			cframes[n] = place(
				moon.Halo,
				CFrame.lookAt(center, center - moon.Away) * CFrame.Angles(math.pi / 2, 0, 0),
				Vector3.new(wide, 6, wide)
			)
		else
			cframes[n] = park
		end
	end
	if moon.Rim then
		n += 1
		parts[n] = moon.Rim.Part
		if shown then
			moon.Rim.Part.Transparency = 1 - 0.7 * fade
			local wide = 2 * moon.Radius * ease(age / 0.5, 2.5)
			cframes[n] = place(moon.Rim, CFrame.new(moon.Ground + UP * 0.15), Vector3.new(wide, 9, wide))
		else
			cframes[n] = park
		end
	end
	-- Kargalar ortadan fışkırır, alanın üstünde döner; sonunda dağılırlar.
	for _, flyer in moon.Flyers do
		local burst = ease(age / 0.7, 2.2)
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
	return n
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
	SoulMesh.Reserve("Flame", 3 * (FIELD_TONGUES + FIELD_CORES) + 16 * (MOB_TONGUES + MOB_CORES))
	SoulMesh.Reserve("Puddle", MAX_FIRES)
	SoulMesh.Reserve("Ring", 3 * CASTERS)
	SoulMesh.Reserve("CrowBody", CASTERS + 2 * FLYERS)
	SoulMesh.Reserve("CrowWing", CASTERS + 2 * FLYERS)
	RunService.PreSimulation:Connect(applyPoses)
end

return CrowNinjaVFX
