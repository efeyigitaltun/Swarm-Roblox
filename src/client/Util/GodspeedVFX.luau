--!strict
-- Godspeed Assassin'in görselleri (sadece istemci, hasar yok):
--   * Cast ("GodspeedCast", Q'da bir kez, oyuncuya bağlı; Direction = ilk hedefe, Radius = uzaklığı): kollarını iki yana
--     açar, ellerinin arasını şimşek yayları sarar; yük iki elden ilk hedefe boşalır.
--   * Chain ("GodspeedChain", çizgi: bir hedeften sıradakine): zincirin halkaları sırayla atlar.
--   * Rush ("GodspeedRush", ultide bir kez, oyuncuya bağlı): şimşekler gövdede gitgide sıklaşır; beden baştan ayağa
--     yıldırıma dönüşür; gökten yıldırım iner, beden yıldırım topu olur ve arkasında yılan gibi kıvrılan şimşekle süzülür.
--     Bitmeye yakın top yeniden bedene toplanır, bu kez ayaktan başa insana döner (süreler: stageOf).
--   * Spark ("GodspeedSpark"): çarpılan düşman; ultideki oyuncu yakınsa elinden şimşek uzanır.
-- Şimşekler Util/SoulMesh'in Bolt şekilleridir: parlak öz ve çevresinde saydam hâle. Parçaların yerini ProjectileRenderer'ın kare döngüsü taşır (Render).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local GodspeedPose = require(script.Parent.GodspeedPose)
local ModelTemplate = require(script.Parent.ModelTemplate)
local SkillPose = require(script.Parent.SkillPose)
local SoulMesh = require(script.Parent.SoulMesh)
local SoulVfxKit = require(script.Parent.SoulVfxKit)

-- Bir şimşek: aynı kırık çizginin özü ve hâlesi. Roll, Flip: her çakışta değişir, şekil başka görünür.
type Bolt = { Core: SoulMesh.Shot, Glow: SoulMesh.Shot?, Roll: number, Flip: boolean }
-- Yerde duran, yanıp sönen şimşek (zincir halkası, çarpma, yıldırım).
type Arc = { Bolt: Bolt, From: Vector3, To: Vector3, Start: number, Time: number, Grow: number, Wide: number }
type Ring = { Shot: SoulMesh.Shot, At: Vector3, Start: number, Size: number }
type Hit = { At: Vector3, Time: number, Size: number } -- zamanı gelince patlayacak çarpma
-- Gövdede gezen şimşek: iki ucu da bir uzva bağlıdır.
type Crawl = { Bolt: Bolt, From: BasePart, FromAt: Vector3, To: BasePart, ToAt: Vector3, Out: Vector3, Until: number }
-- Işık izi: uzva takılı, koşunca arkada kalan şerit.
type Ribbon = { Anchor: BasePart, Trail: Trail }
type Wake = { Hands: { Ribbon }, Body: Ribbon?, Lamp: BasePart?, Aura: BasePart?, Glow: Highlight }
-- Dallı şimşek; kısa ömürlüdür, ömrü bitince başka yöne çakar.
type Ray = { Bolt: Bolt, Out: Vector3, Long: number, From: number, Until: number }
-- Yıldırım topu: baş ve geçtiği yolu izleyen, kuyruğa doğru incelen gövde.
type Serpent = {
	-- Gizlenen karakter parçaları ve çıkartmaları (LocalTransparencyModifier). Share: baştan ayağa sırası (0 baş, 1 ayak).
	Skin: { { Object: any, Share: number } },
	Bones: { { Part: BasePart, Size: Vector3, Core: Vector3, Share: number } }, -- yıldırım bedenin uzuvları
	Shells: { SoulMesh.Shot }, -- öz ve iki hâle
	Beads: { SoulMesh.Shot }, -- gövdenin ince, parlak özü
	Spots: { Vector3 }, -- Beads'in bu karedeki yerleri
	Long: number, -- Spots'un geçerli olanları (yol kısayken azdır)
	Strands: { Bolt }, -- özün çevresine sarılan şimşekler: her tel STRAND_PARTS parça
	Thorns: { Ray }, -- önce baştan, sonra gövdeden dışarı çakanlar
	Path: { Vector3 }, -- başın geçtiği yerler, yeniden eskiye
	Bodied: boolean?, -- öz parçaları şu an beden mi (rengi ve saydamlığı ayrıdır)
	Head: Vector3,
	Scar: Vector3, -- yolda kalan şimşeğin son ucu
}
type Cast = {
	UserId: number,
	Character: Model,
	Root: BasePart,
	Joints: SkillPose.Joints,
	Lower: number, -- bacakların poz ağırlığı (yürürken 0)
	Run: number, -- koşma payı
	Hands: { BasePart }, -- sağ, sol
	Grip: CFrame,
	Limbs: { BasePart },
	Bows: { Bolt }, -- Q'da ellerin arasındaki yaylar
	Skill: { Start: number, Yaw: number, Target: Vector3, Thrown: boolean, Hops: number, Tip: Vector3 }?,
	Rush: {
		Start: number,
		Until: number,
		Struck: boolean,
		Balled: boolean, -- top oldu
		Back: boolean, -- yeniden bedene toplanıyor
		Crawls: { Crawl },
		Wake: Wake?,
		Taken: boolean,
		Serpent: Serpent?,
		NextPulse: number,
		NextSky: number,
	}?,
}

local WHITE, CYAN, BLUE = Color3.fromRGB(236, 252, 255), Color3.fromRGB(74, 196, 255), Color3.fromRGB(66, 110, 255)
local BODY = Color3.fromRGB(176, 232, 255) -- yıldırım beden
local VIOLET = Color3.fromRGB(150, 118, 255)
local CORES: { SoulMesh.Kind } = { "BoltA", "BoltB", "BoltC" }
local GLOWS: { SoulMesh.Kind } = { "BoltAGlow", "BoltBGlow", "BoltCGlow" }
local BOW_CORES: { SoulMesh.Kind } = { "BowA", "BowB" }
local BOW_GLOWS: { SoulMesh.Kind } = { "BowAGlow", "BowBGlow" }
local RAY_CORES: { SoulMesh.Kind } = { "RayA", "RayB" }
local RAY_GLOWS: { SoulMesh.Kind } = { "RayAGlow", "RayBGlow" }
local UP = Vector3.yAxis

local CASTERS, RUSHES = 4, 4 -- aynı anda Q'da, ultide çizilen oyuncu
local BOLTS = 52 -- her Bolt şeklinden
local BOWS, BOW_REACH, BOW_FADE = 9, 3.1, 0.22 -- ellerin arasındaki yay: adet, gövdeden uzaklığı (stud), sönmesi (sn)
local FOOT = Vector3.new(0, 2.9, 0) -- kökün yerden yüksekliği
local R6_HAND = CFrame.new(0, -1.02, 0)
local JITTER = 0.045 -- sn; şimşek bu aralıkla başka biçime atlar
local FORK_WIDE = 2.1 -- stud; ellerden hedefe boşalan şimşeğin genişliği
local HOP_EVERY, HOP_GROW, HOP_TIME, HOP_WIDE = 0.045, 0.04, 0.34, 3 -- zincir: halkaların arası, uzama, ömür (sn), genişlik
local HIT_HEIGHT = 1.6 -- stud; düşmanda çarptığı yükseklik
local HIT_BOLTS, HIT_TIME = 2, 0.2 -- çarpınca yere saçılan şimşek
local RING_TIME = 0.3 -- sn
local SKY, SKY_HEIGHT, SKY_TIME = 3, 38, 0.4 -- ulti yıldırımı
local CRAWLS, CRAWL_TIME, CRAWL_WIDE = 16, { 0.07, 0.16 }, 2.2 -- gövdede gezenler: adet, ömür (sn), genişlik
local GROUNDED, HANDED, WHIPS = 2, 3, 4 -- bunların yere sıçrayanı, ellerde çakanı, çevreye uzananı
-- Ultinin aşamaları (sn): hızlanma, baştan ayağa dönüşme, topa toplanma; bitişte kuyruğun çekilmesi, bedene toplanma
-- (yine MORPH), ayaktan başa insana dönme, insan olarak kalan son an.
local CHARGE, CHANGE, MORPH = 1, 1.1, 0.28
local TAIL, BACK, END = 0.35, 1.2, 0.45
local BODY_SIZE, BODY_RAY = Vector3.new(0.46, 1.25, 0.46), 0.6 -- yıldırım bedenin uzuvları (gerçeğine oranı), çakanların boy payı
local SOFT = 0.18 -- dönüşüm çizgisinin yumuşaklığı (bedenin payı)
local TALL, TOP = 5.5, 2.6 -- stud; bedenin boyu ve tepesinin kökten yüksekliği
local SHELLS = { -- başın özü ve iki hâlesi: çap (stud), saydamlık
	{ Color = WHITE, Wide = 1.6, Clear = 0 },
	{ Color = CYAN, Wide = 2.3, Clear = 0.6 },
	{ Color = BLUE, Wide = 3.4, Clear = 0.88 },
}
local BEADS, BEAD_GAP, BEAD_WIDE = 24, 0.8, 0.32 -- gövdenin özü: adet, arası, başa yakın çapı (stud)
local STRANDS, STRAND_PARTS, STRAND_OUT, STRAND_WIDE = 3, 6, 0.85, 2.2 -- sarılan tel: adet, parçası, özden uzaklığı, genişliği (stud)
local CROWN, THORNS = 15, 11 -- baştan ve gövdeden çakan şimşek
local CROWN_LONG, THORN_LONG = { 2.6, 6.4 }, { 1.8, 4.6 } -- stud; baştan, gövdeden çakanların boyu
local RAY_TIME = { 0.08, 0.2 } -- sn; bir çakışın ömrü
local SCAR, SCAR_TIME = 3.4, 0.26 -- stud, sn; başın yolunda kırık şimşek kalır: parçanın boyu, sönmesi
local LESS = 0.5 -- başka oyuncunun topunda tel ve çakanların payı
local STORM, STORM_HEIGHT = 0.6, 26 -- sn, stud; top varken yanına inen yıldırımların arası, boyu
local PATH, PATH_STEP = 76, 0.25 -- yolun hatırlanan noktası, aralığı (stud)
local WEAVE, WEAVE_SPEED = 2.2, 12.5 -- koşarken yana kıvrılma: stud, rad/sn
local LOOP, LOOP_SPEED = 2.5, 5.2 -- dururken çevrede dönme: stud, rad/sn
local CHARGE_PULSE = { 0.42, 0.24 } -- sn; hızlanırken halkaların arası, başta ve sonda
local PULSE = 0.9 -- sn; dururken ayak altından yayılan halka
local ZAP_REACH = 13 -- stud; ultideki oyuncunun elinden uzanan şimşeğin boyu
local FADE_TIME = 0.4 -- sn; ulti bitince ışığın sönmesi
local SHAKE_THROW, SHAKE_RUSH, SHAKE_RANGE = 0.3, 0.7, 55 -- stud
local WALKING, LEG_BLEND, RUN_BLEND = 1.5, 12, 9 -- stud/sn, 1/sn, 1/sn

local GodspeedVFX = {}

local wakes: { Wake } = {}
local casts: { Cast } = {}
local arcs: { Arc } = {}
local rings: { Ring } = {}
local hits: { Hit } = {}
local sparks: { ParticleEmitter } = {}
local nextSpark = 1
local clock = 0
local pose: { [string]: CFrame } = {}
local over: { [string]: CFrame } = {}
local random = Random.new()
local ease = SoulVfxKit.EaseOut
local rushTime = 12 -- sn; Init Config'ten okur

-- Şimşek --------------------------------------------------------------------------------------------
local function takeBolt(glow: Color3, coreKinds: { SoulMesh.Kind }?, glowKinds: { SoulMesh.Kind }?): Bolt?
	local cores, glows = coreKinds or CORES, glowKinds or GLOWS
	local first = random:NextInteger(1, #cores)
	for k = 0, #cores - 1 do
		local index = (first + k - 1) % #cores + 1
		local core = SoulMesh.Take(cores[index], WHITE, true)
		if core then
			return {
				Core = core,
				Glow = SoulMesh.Take(glows[index], glow, true),
				Roll = random:NextNumber(0, 6.28),
				Flip = random:NextNumber() < 0.5,
			}
		end
	end
	return nil
end

local function giveBolt(bolt: Bolt)
	SoulMesh.Give(bolt.Core)
	SoulMesh.Give(bolt.Glow)
end

local function flicker(now: number, seed: number): number
	-- Her JITTER'da bir değişen, bolt'a özel açı.
	return (math.floor(now / JITTER) * 2.399 + seed) % 6.283
end

-- from'dan to'ya; clear: saydamlık (0 dolu, 1 yok), wide: kırıkların yana açılması (stud).
local function drawBolt(
	bolt: Bolt,
	from: Vector3,
	to: Vector3,
	wide: number,
	clear: number,
	now: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local long = (to - from).Magnitude
	local hidden = long < 0.3 or clear >= 0.97
	local turn = flicker(now, bolt.Roll)
	local flip = (turn * 7 % 2 < 1) ~= bolt.Flip
	local frame = if flip then SoulMesh.Aim(to, from - to, UP) else SoulMesh.Aim(from, to - from, UP)
	frame *= CFrame.Angles(0, turn, 0)
	local sway = math.min(wide, long * 0.28)
	for k = 1, 2 do
		local shot = if k == 1 then bolt.Core else bolt.Glow
		if shot then
			n += 1
			parts[n] = shot.Part
			if hidden then
				cframes[n] = park
			else
				shot.Part.Transparency = if k == 1 then clear else 0.62 + 0.38 * clear
				cframes[n] = SoulMesh.Place(shot, frame, Vector3.new(sway, long, sway))
			end
		end
	end
	return n
end

local function addArc(
	from: Vector3,
	to: Vector3,
	start: number,
	time: number,
	grow: number,
	wide: number,
	glow: Color3,
	forked: boolean?
)
	local bolt = if forked then takeBolt(glow, RAY_CORES, RAY_GLOWS) else takeBolt(glow)
	if bolt then
		table.insert(arcs, { Bolt = bolt, From = from, To = to, Start = start, Time = time, Grow = grow, Wide = wide })
	end
end

local function spark(at: Vector3, count: number)
	local emitter = sparks[nextSpark]
	if emitter then
		nextSpark = nextSpark % #sparks + 1
		(emitter.Parent :: BasePart).CFrame = CFrame.new(at)
		emitter:Emit(count)
	end
end

local function addRing(at: Vector3, now: number, size: number, color: Color3)
	local shot = SoulMesh.Take("Ring", color, true)
	if shot then
		table.insert(rings, { Shot = shot, At = at, Start = now, Size = size })
	end
end

-- Çarpma: kıvılcım, yerde halka, yere saçılan kısa şimşekler. at: yerde.
local function burst(at: Vector3, now: number, size: number)
	spark(at + UP * HIT_HEIGHT, math.round(10 * size))
	addRing(at + UP * 0.15, now, 5.5 * size, CYAN)
	local spin = random:NextNumber(0, 6.28)
	for k = 1, HIT_BOLTS do
		local angle = spin + k * 6.28 / HIT_BOLTS + random:NextNumber(-0.6, 0.6)
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle)) * random:NextNumber(2.6, 4) * size
		addArc(at + UP * HIT_HEIGHT, at + out + UP * 0.1, now, HIT_TIME, 0.03, 1.4 * size, BLUE)
	end
end

-- Oyuncu --------------------------------------------------------------------------------------------
local function castOf(userId: number, root: BasePart): Cast?
	for _, cast in casts do
		if cast.UserId == userId and cast.Root == root then
			return cast
		end
	end
	local character = root.Parent
	if character == nil or not character:IsA("Model") then
		return nil
	end
	local cast: Cast = {
		UserId = userId,
		Character = character,
		Root = root,
		Joints = SkillPose.JointsOf(character),
		Lower = 1,
		Run = 0,
		Bows = {},
		Hands = {},
		Grip = CFrame.identity,
		Limbs = {},
		Skill = nil,
		Rush = nil,
	}
	for _, name in { "RightHand", "LeftHand" } do
		local hand = character:FindFirstChild(name)
		if hand and hand:IsA("BasePart") then
			table.insert(cast.Hands, hand)
		end
	end
	if #cast.Hands == 0 then
		cast.Grip = R6_HAND
		for _, name in { "Right Arm", "Left Arm" } do
			local arm = character:FindFirstChild(name)
			if arm and arm:IsA("BasePart") then
				table.insert(cast.Hands, arm)
			end
		end
	end
	for _, name in
		{
			"UpperTorso",
			"LowerTorso",
			"Head",
			"RightUpperArm",
			"RightLowerArm",
			"LeftUpperArm",
			"LeftLowerArm",
			"RightUpperLeg",
			"RightLowerLeg",
			"LeftUpperLeg",
			"LeftLowerLeg",
			"Torso",
			"Right Arm",
			"Left Arm",
			"Right Leg",
			"Left Leg",
		}
	do
		local limb = character:FindFirstChild(name)
		if limb and limb:IsA("BasePart") then
			table.insert(cast.Limbs, limb)
		end
	end
	table.insert(casts, cast)
	return cast
end

-- Yıldırım topu ------------------------------------------------------------------------------------
-- Bedenin share payındaki yeri ne kadar yıldırım (0 insan, 1 yıldırım); lit: dönüşüm çizgisinin indiği pay.
local function litAt(share: number, lit: number): number
	return math.clamp((lit * (1 + SOFT) - share) / SOFT, 0, 1)
end

local function hide(serpent: Serpent, lit: number)
	for _, skin in serpent.Skin do
		local clear = litAt(skin.Share, lit)
		if skin.Object.LocalTransparencyModifier ~= clear then
			skin.Object.LocalTransparencyModifier = clear
		end
	end
end

-- Ultinin aşaması. lit: bedenin yıldırım olan payı, ball: topa toplanma, tail: kuyruğun uzunluk payı.
local function stageOf(age: number, rest: number): (number, number, number)
	local human = rest - END
	local lit = math.min((age - CHARGE) / CHANGE, human / BACK)
	local ball = math.min((age - CHARGE - CHANGE) / MORPH, (human - BACK) / MORPH)
	return math.clamp(lit, 0, 1), math.clamp(ball, 0, 1), math.clamp((human - BACK - MORPH) / TAIL, 0, 1)
end

local function endSerpent(cast: Cast)
	local rush = cast.Rush
	local serpent = rush and rush.Serpent
	if rush and serpent then
		hide(serpent, 0)
		SoulMesh.GiveAll(serpent.Shells)
		SoulMesh.GiveAll(serpent.Beads)
		for _, bolt in serpent.Strands do
			giveBolt(bolt)
		end
		for _, ray in serpent.Thorns do
			giveBolt(ray.Bolt)
		end
		rush.Serpent = nil
	end
end

-- Özün görünüşü: beden hâlinde uzuvların içinde ince ışık, top hâlinde beyazdan maviye incelen ince ip.
local function tint(serpent: Serpent, bodied: boolean)
	if serpent.Bodied == bodied then
		return
	end
	serpent.Bodied = bodied
	for k, shot in serpent.Beads do
		local share = (k - 1) / (BEADS - 1)
		shot.Part.Color = if bodied
			then BODY
			elseif share < 0.4 then WHITE:Lerp(CYAN, share / 0.4)
			else CYAN:Lerp(BLUE, (share - 0.4) / 0.6)
		shot.Part.Transparency = if bodied then 0.12 else 0
	end
end

local function newSerpent(cast: Cast): Serpent
	local here = cast.Root.Position
	local serpent: Serpent = {
		Skin = {},
		Bones = {},
		Shells = {},
		Beads = {},
		Spots = table.create(BEADS, here),
		Long = 0,
		Strands = {},
		Thorns = {},
		Path = { here },
		Head = here,
		Scar = here,
	}
	local function shareOf(part: BasePart): number
		return math.clamp((here.Y + TOP - part.Position.Y) / TALL, 0, 1)
	end
	for _, object in cast.Character:GetDescendants() do
		local part = if object:IsA("Decal") then object.Parent else object
		if part and part:IsA("BasePart") and part ~= cast.Root then
			table.insert(serpent.Skin, { Object = object, Share = shareOf(part) })
		end
	end
	for _, object in cast.Character:GetChildren() do
		if object:IsA("BasePart") and object ~= cast.Root then
			local size = object.Size
			local core = if object.Name == "Head" then size * 0.8 else size * BODY_SIZE
			table.insert(serpent.Bones, { Part = object, Size = size, Core = core, Share = shareOf(object) })
		end
	end
	for _, shell in SHELLS do
		local shot = SoulMesh.Take("Bead", shell.Color, true)
		if shot then
			shot.Part.Transparency = shell.Clear
			table.insert(serpent.Shells, shot)
		end
	end
	for _ = 1, BEADS do
		local shot = SoulMesh.Take("Bead", CYAN, true)
		if shot then
			table.insert(serpent.Beads, shot)
		end
	end
	-- Kendi topun tam, takım arkadaşınınki seyrek çizilir (mobil bütçe).
	local mine = cast.UserId == Players.LocalPlayer.UserId
	for k = 1, math.ceil(STRANDS * (if mine then 1 else LESS)) * STRAND_PARTS do
		local bolt = takeBolt(if k <= STRAND_PARTS then BLUE else CYAN)
		if bolt then
			table.insert(serpent.Strands, bolt)
		end
	end
	for k = 1, math.ceil((CROWN + THORNS) * (if mine then 1 else LESS)) do
		local bolt = takeBolt(if k % 3 == 0 then VIOLET elseif k % 3 == 1 then CYAN else BLUE, RAY_CORES, RAY_GLOWS)
		if bolt then
			table.insert(serpent.Thorns, { Bolt = bolt, Out = UP, Long = 1, From = 0, Until = 0 })
		end
	end
	return serpent
end

-- Başın yeri: dururken çevrede döner, koşarken yolun iki yanına kıvrılır; hep alçalıp yükselir.
local function serpentHead(cast: Cast, age: number): Vector3
	local a = age * LOOP_SPEED
	local idle = Vector3.new(math.cos(a) * LOOP, 0.9 + 1.3 * math.sin(a * 1.6), math.sin(a) * LOOP)
	local velocity = cast.Root.AssemblyLinearVelocity
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	local ahead = if flat.Magnitude > WALKING then flat.Unit else cast.Root.CFrame.LookVector
	local b = age * WEAVE_SPEED
	local moving = ahead * 1.5 + ahead:Cross(UP) * (WEAVE * math.sin(b)) + UP * (0.7 + 1.1 * math.sin(b * 0.63))
	return cast.Root.Position + idle:Lerp(moving, cast.Run)
end

-- Dışarı bakan yön; her çakışta başka yere döner.
local function outward(now: number, seed: number): Vector3
	local turn = flicker(now, seed)
	local rise = math.sin(turn * 5 + seed)
	local flat = math.sqrt(1 - rise * rise)
	return Vector3.new(math.cos(turn) * flat, rise, math.sin(turn) * flat)
end

-- Gövdenin k. yeri; 0 baştır, kuyruğun ötesi kuyruk ucudur.
local function spotOf(serpent: Serpent, k: number): Vector3
	local index = math.min(k, serpent.Long)
	return if index < 1 then serpent.Head else serpent.Spots[index]
end

-- Yeni çakış. Baştakiler küreye eşit dağılsın diye her biri kendi bölgesinde (Fibonacci küresi) oynar.
local function aimRay(ray: Ray, k: number, crown: number, now: number)
	local shift = Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), random:NextNumber(-1, 1))
	local size = THORN_LONG
	if k <= crown then
		local rise = 1 - 2 * (k - 0.5) / crown
		local flat = math.sqrt(1 - rise * rise)
		shift = Vector3.new(math.cos(k * 2.399) * flat, rise, math.sin(k * 2.399) * flat) + shift * 0.38
		size = CROWN_LONG
	end
	ray.Out = if shift.Magnitude > 0.05 then shift.Unit else UP
	-- Çoğu kısa, birkaçı uzun.
	ray.Long = size[1] + (size[2] - size[1]) * random:NextNumber() ^ 1.6
	ray.Bolt.Roll = random:NextNumber(0, 6.28)
	ray.From, ray.Until = now, now + random:NextNumber(RAY_TIME[1], RAY_TIME[2])
end

-- Özün çevresine sarılan teller, baştan ve gövdeden dışarı çakanlar.
local function renderStorm(
	serpent: Serpent,
	ground: number,
	now: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local step = BEADS / STRAND_PARTS
	for k, bolt in serpent.Strands do
		local strand, part = (k - 1) // STRAND_PARTS, (k - 1) % STRAND_PARTS
		-- Aynı telin parçaları uç uca gelir: ortak uç aynı açıdan hesaplanır.
		local a, b = math.round(part * step), math.round((part + 1) * step)
		local slim, slimmer = STRAND_OUT * (1 - part / STRAND_PARTS), STRAND_OUT * (1 - (part + 1) / STRAND_PARTS)
		local from = spotOf(serpent, a) + outward(now, strand * 2.1 + part * 1.7) * slim
		local to = spotOf(serpent, b) + outward(now, strand * 2.1 + (part + 1) * 1.7) * slimmer
		local clear = if part * step >= serpent.Long then 1 else 0
		n = drawBolt(bolt, from, to, STRAND_WIDE * (1 - 0.4 * part / STRAND_PARTS), clear, now, parts, cframes, n, park)
	end
	local crown = math.round(#serpent.Thorns * CROWN / (CROWN + THORNS))
	for k, ray in serpent.Thorns do
		if now >= ray.Until then
			aimRay(ray, k, crown, now)
		end
		-- Fırlar, sonra söner; ömürleri ayrıdır, hepsi birden yanıp sönmez.
		local share = (now - ray.From) / (ray.Until - ray.From)
		local clear = 0.75 * math.clamp((share - 0.45) / 0.55, 0, 1)
		local long = ray.Long * (0.7 + 0.3 * math.min(share * 4, 1))
		local from, hidden = serpent.Head + ray.Out * 0.55, false
		if k > crown then
			local index = math.round((k - crown) * BEADS / (#serpent.Thorns - crown + 1))
			from, hidden = spotOf(serpent, index), index > serpent.Long
		end
		if ray.Out.Y < -0.2 then
			long = math.min(long, math.max((from.Y - ground) / -ray.Out.Y, 0.5)) -- yerin altına girmez
		end
		local frame = SoulMesh.Aim(from, ray.Out, UP) * CFrame.Angles(0, ray.Bolt.Roll, 0)
		for layer = 1, 2 do
			local shot = if layer == 1 then ray.Bolt.Core else ray.Bolt.Glow
			if shot then
				n += 1
				parts[n] = shot.Part
				shot.Part.Transparency = if layer == 1 then clear else 0.74 + 0.26 * clear
				cframes[n] = if hidden then park else SoulMesh.Place(shot, frame, Vector3.one * long)
			end
		end
	end
	return n
end

local function renderSerpent(
	serpent: Serpent,
	cast: Cast,
	age: number,
	tail: number,
	now: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	hide(serpent, 1)
	tint(serpent, false)
	local path = serpent.Path
	local head = serpentHead(cast, age)
	if (head - serpent.Head).Magnitude > 20 then
		table.clear(path) -- ışınlandı: gövde yeni yerden uzar
		path[1] = head
		serpent.Scar = head
	elseif (head - serpent.Scar).Magnitude >= SCAR then
		addArc(serpent.Scar, head, now, SCAR_TIME, 0.01, 1.6, BLUE)
		serpent.Scar = head
	end
	serpent.Head = head
	if (head - path[1]).Magnitude >= PATH_STEP then
		table.insert(path, 1, head)
		path[PATH + 1] = nil
	end
	-- Baş ve öz her çakışta başka kalınlıktadır: ışık titrer.
	local beat = 0.88 + 0.24 * flicker(now, 0) / 6.283
	serpent.Long = 0
	for k, shot in serpent.Shells do
		n += 1
		parts[n] = shot.Part
		cframes[n] = SoulMesh.Place(shot, CFrame.new(head), Vector3.one * (SHELLS[k].Wide * beat))
	end
	-- Gövde: başın geçtiği yol boyunca eşit aralıkla dizilir.
	local from, index, walked = head, 1, 0
	for k, shot in serpent.Beads do
		local goal = k * BEAD_GAP
		local to = path[index]
		while to and walked + (to - from).Magnitude < goal do
			walked += (to - from).Magnitude
			from = to
			index += 1
			to = path[index]
		end
		n += 1
		parts[n] = shot.Part
		if to == nil or k > #serpent.Beads * tail then
			cframes[n] = park
			continue
		end
		local at = from + (to - from).Unit * (goal - walked)
		serpent.Spots[k], serpent.Long = at, k
		-- Yön birkaç nokta öteden alınır; dönüşlerde gövde kırılmaz.
		local along = path[math.max(index - 2, 1)] - path[math.min(index + 2, #path)]
		if along.Magnitude < 0.05 then
			along = from - to
		end
		local wide = BEAD_WIDE * beat * (1 - k / (#serpent.Beads + 1)) ^ 0.75
		cframes[n] =
			SoulMesh.Place(shot, SoulMesh.Aim(at, along, UP), Vector3.new(wide, math.max(wide, BEAD_GAP * 1.5), wide))
	end
	return n
end

-- Yıldırım beden: topun şimşekleri uzuvların yerini alır, ball büyüdükçe başta toplanır.
local function renderBody(
	serpent: Serpent,
	cast: Cast,
	age: number,
	lit: number,
	ball: number,
	now: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	hide(serpent, lit)
	tint(serpent, true)
	local pull = ball * ball
	local head = cast.Root.Position:Lerp(serpentHead(cast, age), pull)
	table.clear(serpent.Path)
	serpent.Path[1], serpent.Head, serpent.Scar, serpent.Long = head, head, head, 0
	local beat = 0.88 + 0.24 * flicker(now, 0) / 6.283
	for k, shot in serpent.Shells do
		n += 1
		parts[n] = shot.Part
		cframes[n] = if ball <= 0.02
			then park
			else SoulMesh.Place(shot, CFrame.new(head), Vector3.one * (SHELLS[k].Wide * beat * ball))
	end
	local bones = serpent.Bones
	for k, shot in serpent.Beads do
		local bone = bones[k]
		local glow = if bone then litAt(bone.Share, lit) * (1 - 0.8 * pull) else 0
		n += 1
		parts[n] = shot.Part
		if glow <= 0.02 then
			cframes[n] = park
			continue
		end
		local frame = bone.Part.CFrame
		cframes[n] =
			SoulMesh.Place(shot, frame + (head - frame.Position) * pull, bone.Core * (beat * (0.5 + 0.5 * glow)))
	end
	for k, bolt in serpent.Strands do
		local bone = bones[(k - 1) % #bones + 1]
		local frame, half = bone.Part.CFrame, bone.Size.Y * 0.62
		local side = bone.Size.X * 0.4
		local from = (frame * Vector3.new(0, half, 0) + outward(now, k * 1.3) * side):Lerp(head, pull)
		local to = (frame * Vector3.new(0, -half, 0) + outward(now, k * 2.9) * side):Lerp(head, pull)
		n = drawBolt(bolt, from, to, 1.9, 1 - litAt(bone.Share, lit), now, parts, cframes, n, park)
	end
	for k, ray in serpent.Thorns do
		if now >= ray.Until then
			aimRay(ray, k, 0, now)
		end
		local bone = bones[(k * 7) % #bones + 1]
		local hidden = litAt(bone.Share, lit) < 0.5
		local share = (now - ray.From) / (ray.Until - ray.From)
		local clear = 0.75 * math.clamp((share - 0.45) / 0.55, 0, 1)
		local from = bone.Part.Position:Lerp(head, pull)
		local frame = SoulMesh.Aim(from, ray.Out, UP) * CFrame.Angles(0, ray.Bolt.Roll, 0)
		for layer = 1, 2 do
			local shot = if layer == 1 then ray.Bolt.Core else ray.Bolt.Glow
			if shot then
				n += 1
				parts[n] = shot.Part
				shot.Part.Transparency = if layer == 1 then clear else 0.74 + 0.26 * clear
				cframes[n] = if hidden then park else SoulMesh.Place(shot, frame, Vector3.one * (ray.Long * BODY_RAY))
			end
		end
	end
	return n
end

-- Oyuncunun yanına gökten dallı bir yıldırım iner.
local function strike(spot: Vector3, ground: number, now: number)
	local angle = random:NextNumber(0, 6.28)
	local at = Vector3.new(spot.X + math.cos(angle) * 3.5, ground, spot.Z + math.sin(angle) * 3.5)
	local top = at + Vector3.new(random:NextNumber(-7, 7), STORM_HEIGHT, random:NextNumber(-7, 7))
	addArc(top, at, now, 0.3, 0.05, 9, CYAN, true)
	burst(at, now, 1.1)
end

local function endRush(cast: Cast)
	endSerpent(cast)
	local rush = cast.Rush
	if rush == nil then
		return
	end
	for _, crawl in rush.Crawls do
		giveBolt(crawl.Bolt)
	end
	local wake = rush.Wake
	if wake then
		wake.Glow.Adornee, wake.Glow.Enabled = nil, false
		for _, ribbon in wake.Hands do
			ribbon.Trail.Enabled = false
			SoulVfxKit.Park(ribbon.Anchor)
		end
		if wake.Body then
			wake.Body.Trail.Enabled = false
			SoulVfxKit.Park(wake.Body.Anchor)
		end
		if wake.Aura then
			(wake.Aura:FindFirstChildOfClass("ParticleEmitter") :: ParticleEmitter).Enabled = false
			SoulVfxKit.Park(wake.Aura)
		end
		if wake.Lamp then
			(wake.Lamp:FindFirstChildOfClass("PointLight") :: PointLight).Enabled = false
			SoulVfxKit.Park(wake.Lamp)
		end
		table.insert(wakes, wake)
	end
	cast.Rush = nil
end

local function endBows(cast: Cast)
	for _, bow in cast.Bows do
		giveBolt(bow)
	end
	table.clear(cast.Bows)
end

local function finish(index: number)
	local cast = casts[index]
	endRush(cast)
	SkillPose.Restore(cast.Joints)
	endBows(cast)
	table.remove(casts, index)
end

-- Parmakların ucu.
local function tipOf(cast: Cast, side: number): Vector3
	local hand = cast.Hands[side] or cast.Hands[1]
	return if hand then (hand.CFrame * cast.Grip * CFrame.new(0, -0.35, 0)).Position else cast.Root.Position
end

-- Q -------------------------------------------------------------------------------------------------
function GodspeedVFX.Cast(now: number, userId: number, root: BasePart, yaw: number, distance: number)
	local cast = castOf(userId, root)
	if cast then
		local target = root.Position - FOOT + CFrame.Angles(0, yaw, 0).LookVector * distance + UP * HIT_HEIGHT
		endBows(cast)
		cast.Skill = { Start = now, Yaw = yaw, Target = target, Thrown = false, Hops = 0, Tip = target }
		spark(root.Position, 6)
	end
end

-- from: vurulan düşman, direction ve length: sıradakine. Sunucu halkaları Cast'ten hemen sonra, sırayla gönderir.
function GodspeedVFX.Chain(now: number, from: Vector3, direction: Vector3, length: number)
	local best: Cast?, bestAway = nil, 12
	for _, cast in casts do
		local skill = cast.Skill
		if skill and now - skill.Start < 0.1 then
			local gap = skill.Tip - from
			local away = Vector3.new(gap.X, 0, gap.Z).Magnitude
			if away < bestAway then
				best, bestAway = cast, away
			end
		end
	end
	local skill = best and best.Skill
	local start, order = now, 0
	local at = from + UP * HIT_HEIGHT
	local to = at + direction * length
	if skill then
		if skill.Hops == 0 then
			skill.Target = at -- ilk hedefin kesin yeri
		end
		skill.Hops += 1
		order, start = skill.Hops, skill.Start + GodspeedPose.Throw + HOP_GROW
		skill.Tip = to
	end
	start += HOP_EVERY * math.max(order - 1, 0)
	addArc(at, to, start, HOP_TIME, HOP_GROW, HOP_WIDE, CYAN)
	table.insert(hits, { At = to - UP * HIT_HEIGHT, Time = start + HOP_GROW, Size = 1 })
end

local function throw(cast: Cast, now: number)
	local skill = cast.Skill
	if skill == nil then
		return
	end
	-- İki elden ve göğüsten çıkar, hedefte birleşir; yıldırım topundayken toptan boşalır.
	local rush = cast.Rush
	local serpent = rush and rush.Serpent
	if serpent then
		addArc(serpent.Head, skill.Target, now, HOP_TIME, HOP_GROW, HOP_WIDE * 1.3, BLUE)
	end
	for side = 1, if serpent then 0 else #cast.Hands do
		local palm = tipOf(cast, side)
		addArc(palm, skill.Target, now, HOP_TIME, HOP_GROW, FORK_WIDE, BLUE)
		spark(palm, 12)
	end
	addArc(
		if serpent then serpent.Head else cast.Root.Position + UP * 0.6,
		skill.Target,
		now,
		HOP_TIME,
		HOP_GROW,
		HOP_WIDE,
		CYAN
	)
	table.insert(hits, { At = skill.Target - UP * HIT_HEIGHT, Time = now + HOP_GROW, Size = 1.3 })
	addRing(cast.Root.Position - FOOT + UP * 0.15, now, 9, BLUE)
	SoulVfxKit.Shake(cast.Root.Position, SHAKE_THROW, SHAKE_RANGE)
end

-- Ellerin arasındaki şimşek yayları: gövdenin çevresinde koza gibi döner.
local function renderBows(
	cast: Cast,
	now: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local skill = cast.Skill
	local rush = cast.Rush
	if skill == nil or #cast.Hands < 2 or (rush and rush.Serpent) then
		return n
	end
	local time = now - skill.Start
	if time < GodspeedPose.Open then
		return n
	end
	if #cast.Bows == 0 then
		for k = 1, BOWS do
			local bow = takeBolt(if k % 3 == 0 then BLUE else CYAN, BOW_CORES, BOW_GLOWS)
			if bow then
				table.insert(cast.Bows, bow)
			end
		end
	end
	local from, to = tipOf(cast, 1), tipOf(cast, 2)
	local way = to - from
	local fade = math.clamp((GodspeedPose.SkillTime - 0.08 - time) / BOW_FADE, 0, 1)
	local open = ease((time - GodspeedPose.Open) / 0.09, 2)
	local frame = SoulMesh.Aim(from, way, UP)
	for k, bow in cast.Bows do
		-- Her çakışta yerinden biraz oynar; yaylar çevreye eşit dağılır.
		local beat = flicker(now, bow.Roll)
		local around = 6.283 * k / #cast.Bows + 0.5 * math.sin(beat * 3) + time * 2
		local reach = BOW_REACH * open * (0.72 + 0.28 * math.sin(beat * 5 + k))
		for layer = 1, 2 do
			local shot = if layer == 1 then bow.Core else bow.Glow
			if shot then
				n += 1
				parts[n] = shot.Part
				if fade <= 0.03 or way.Magnitude < 1 then
					cframes[n] = park
				else
					shot.Part.Transparency = if layer == 1 then 1 - fade else 1 - 0.4 * fade
					cframes[n] = SoulMesh.Place(
						shot,
						frame * CFrame.Angles(0, around, 0),
						Vector3.new(reach, way.Magnitude, reach)
					)
				end
			end
		end
	end
	return n
end

-- Ulti ----------------------------------------------------------------------------------------------
function GodspeedVFX.Rush(now: number, userId: number, root: BasePart)
	local cast = castOf(userId, root)
	if cast then
		endRush(cast)
		cast.Rush = {
			Start = now,
			Until = now + rushTime,
			Struck = false,
			Balled = false,
			Back = false,
			Crawls = {},
			Wake = table.remove(wakes),
			Taken = false,
			Serpent = nil,
			NextPulse = now + GodspeedPose.Strike,
			NextSky = 0,
		}
		spark(root.Position, 10)
	end
end

function GodspeedVFX.Spark(now: number, at: Vector3, radius: number)
	local best: Cast?, bestAway = nil, ZAP_REACH
	for _, cast in casts do
		if cast.Rush then
			local gap = cast.Root.Position - at
			local away = Vector3.new(gap.X, 0, gap.Z).Magnitude
			if away < bestAway then
				best, bestAway = cast, away
			end
		end
	end
	if best then
		local side = if best.Root.CFrame:PointToObjectSpace(at).X >= 0 then 1 else 2
		local bestRush = best.Rush
		local serpent = bestRush and bestRush.Serpent
		addArc(
			if serpent then serpent.Head else tipOf(best, side),
			at + UP * HIT_HEIGHT,
			now,
			0.24,
			0.03,
			2.6,
			CYAN,
			serpent ~= nil
		)
	end
	burst(at, now, radius / 3)
end

-- Uzvun yüzeyinde rastgele nokta (uzvun eksenlerinde).
local function skin(limb: BasePart): Vector3
	local size = limb.Size
	local angle = random:NextNumber(0, 6.28)
	return Vector3.new(
		math.cos(angle) * size.X * 0.8,
		random:NextNumber(-0.5, 0.5) * size.Y,
		math.sin(angle) * size.Z * 0.9
	)
end

local function reach(crawl: Crawl, limbs: { BasePart }, now: number)
	-- İkinci uzuv birincinin yakınındakilerden seçilir; şimşek gövdeyi sarar.
	crawl.From = limbs[random:NextInteger(1, #limbs)]
	crawl.To = crawl.From
	local near = 3.2
	for _ = 1, 4 do
		local other = limbs[random:NextInteger(1, #limbs)]
		local away = (other.Position - crawl.From.Position).Magnitude
		if other ~= crawl.From and away < near then
			crawl.To, near = other, away
		end
	end
	crawl.FromAt, crawl.ToAt = skin(crawl.From), skin(crawl.To)
	crawl.Out = Vector3.new(random:NextNumber(-1, 1), random:NextNumber(0.1, 1.3), random:NextNumber(-1, 1)).Unit
	crawl.Until = now + random:NextNumber(CRAWL_TIME[1], CRAWL_TIME[2])
end

local function renderRush(
	cast: Cast,
	now: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local rush = cast.Rush
	if rush == nil then
		return n
	end
	local age = now - rush.Start
	local ground = cast.Root.Position - FOOT
	if not rush.Struck and age >= GodspeedPose.Strike then
		rush.Struck = true
		burst(ground, now, 1)
		SoulVfxKit.Dust(ground, 6)
		SoulVfxKit.Shake(ground, SHAKE_THROW, SHAKE_RANGE)
		for _ = 1, if #cast.Limbs > 0 then CRAWLS else 0 do
			local bolt = takeBolt(CYAN)
			if bolt then
				local limb = cast.Limbs[1]
				local crawl: Crawl = {
					Bolt = bolt,
					From = limb,
					FromAt = Vector3.zero,
					To = limb,
					ToAt = Vector3.zero,
					Out = UP,
					Until = 0,
				}
				table.insert(rush.Crawls, crawl)
			end
		end
	end
	local fade = math.clamp((rush.Until - now) / FADE_TIME, 0, 1)
	local here = cast.Root.Position
	local lit, ball, tail = stageOf(age, rush.Until - now)
	if lit > 0 and rush.Serpent == nil then
		rush.Serpent = newSerpent(cast)
	elseif lit <= 0 and rush.Serpent then
		endSerpent(cast)
		burst(ground, now, 1.4)
		spark(here, 24)
	end
	local serpent = rush.Serpent
	if ball > 0 and not rush.Balled then
		-- Beden topa toplanırken gökten yıldırım iner.
		rush.Balled = true
		rush.NextSky = now + STORM
		for k = 1, SKY do
			local lean = Vector3.new(random:NextNumber(-7, 7), SKY_HEIGHT, random:NextNumber(-7, 7))
			addArc(
				ground + lean,
				ground + UP,
				now,
				SKY_TIME,
				0.03,
				if k == 1 then 5.5 else 3.5,
				if k == 1 then CYAN else BLUE
			)
		end
		burst(ground, now, 2.2)
		addRing(ground + UP * 0.2, now + 0.06, 19, BLUE)
		spark(cast.Root.Position, 40)
		SoulVfxKit.Dust(ground, 10)
		SoulVfxKit.Flash(now, cast.Root.Position, 3)
		SoulVfxKit.Shake(ground, SHAKE_RUSH, SHAKE_RANGE)
	elseif rush.Balled and ball < 1 and tail <= 0 and not rush.Back then
		rush.Back = true
		burst(ground, now, 1.6)
		addRing(ground + UP * 0.2, now + 0.05, 13, BLUE)
		SoulVfxKit.Flash(now, here, 2.4)
		SoulVfxKit.Shake(ground, SHAKE_THROW, SHAKE_RANGE)
	end
	if serpent and ball >= 1 then
		n = renderSerpent(serpent, cast, age, tail, now, parts, cframes, n, park)
		n = renderStorm(serpent, ground.Y, now, parts, cframes, n, park)
		if now >= rush.NextSky then
			rush.NextSky = now + STORM * random:NextNumber(0.7, 1.3)
			strike(spotOf(serpent, random:NextInteger(0, BEADS)), ground.Y, now)
		end
	elseif serpent then
		n = renderBody(serpent, cast, age, lit, ball, now, parts, cframes, n, park)
	end
	local rising = math.clamp(age / CHARGE, 0, 1)
	if rush.Struck and fade >= 1 and now >= rush.NextPulse then
		if ball > 0 then
			rush.NextPulse = now + PULSE
			if cast.Run < 0.3 then
				addRing(ground + UP * 0.15, now, 10, CYAN)
			end
		else
			-- Hızlanma: halkalar ve kıvılcımlar gitgide sıklaşır; dönüşürken kıvılcım çizginin olduğu yerdedir.
			rush.NextPulse = now + CHARGE_PULSE[1] + (CHARGE_PULSE[2] - CHARGE_PULSE[1]) * rising
			addRing(ground + UP * 0.15, now, 3 + 3.5 * rising, if rising < 1 then BLUE else CYAN)
			spark(here + UP * (if lit > 0 then TOP - TALL * lit else 0), math.round(3 + 7 * rising))
		end
	end
	local busy = math.ceil(#rush.Crawls * (0.2 + 0.8 * rising))
	for k, crawl in rush.Crawls do
		if now >= crawl.Until then
			reach(crawl, cast.Limbs, now)
		end
		local from, to = crawl.From.CFrame * crawl.FromAt, crawl.To.CFrame * crawl.ToAt
		if ball > 0 or k > busy then
			-- Top hâlinde gövde yoktur; hızlanırken şimşekler birer birer eklenir.
			to = from
		elseif k <= GROUNDED then
			-- Ayaklardan yere sıçrar.
			to = Vector3.new(to.X + crawl.ToAt.X * 2.5, ground.Y + 0.1, to.Z + crawl.ToAt.Z * 3)
		elseif k <= GROUNDED + HANDED then
			-- Ellerin çevresinde çakar.
			from = tipOf(cast, k % 2 + 1)
			to = from + crawl.Out * Vector3.new(1.3, -1.1, 1.3)
		elseif k <= GROUNDED + HANDED + WHIPS then
			-- Gövdeden yukarı ve dışarı uzanır.
			to = from + crawl.Out * 2.4
		end
		n = drawBolt(crawl.Bolt, from, to, CRAWL_WIDE, 1 - fade, now, parts, cframes, n, park)
	end
	local wake = rush.Wake
	if wake and rush.Struck then
		local glow = wake.Glow
		glow.FillTransparency = 1 - 0.16 * fade * rising
		glow.OutlineTransparency = 1 - 0.95 * fade * rising
		glow.Enabled = serpent == nil -- yıldırım hâlinde karakter görünmez
		for k, ribbon in wake.Hands do
			n += 1
			parts[n], cframes[n] = ribbon.Anchor, CFrame.new(tipOf(cast, k))
		end
		if wake.Body then
			n += 1
			parts[n], cframes[n] = wake.Body.Anchor, CFrame.new(if serpent then serpent.Head else here)
		end
		if wake.Aura then
			n += 1
			parts[n], cframes[n] = wake.Aura, CFrame.new(ground + UP * 0.4)
		end
		if wake.Lamp then
			n += 1
			parts[n], cframes[n] = wake.Lamp, CFrame.new(if serpent then serpent.Head else here)
		end
		if not rush.Taken then
			rush.Taken = true
			glow.Adornee = cast.Character
			if wake.Lamp then
				(wake.Lamp:FindFirstChildOfClass("PointLight") :: PointLight).Enabled = true
			end
		elseif age > GodspeedPose.Strike + 0.1 then
			-- İz, parça oyuncuya ışınlandıktan sonra açılır; park yerinden çizgi çekmez.
			local on = fade > 0.5
			for _, ribbon in wake.Hands do
				ribbon.Trail.Enabled = on and ball <= 0
			end
			if wake.Body then
				wake.Body.Trail.Enabled = on and ball > 0
			end
			if wake.Aura then
				(wake.Aura:FindFirstChildOfClass("ParticleEmitter") :: ParticleEmitter).Enabled = on
			end
		end
	end
	return n
end

-- Eklemler fizikten hemen önce yazılır: animasyonun o karedeki pozunun üstüne gelir.
local function applyPoses(dt: number)
	for _, cast in casts do
		local skill, rush = cast.Skill, cast.Rush
		local velocity = cast.Root.AssemblyLinearVelocity
		local walking = Vector3.new(velocity.X, 0, velocity.Z).Magnitude > WALKING
		local drop, weight = 0, 0
		cast.Run += ((if walking then 1 else 0) - cast.Run) * math.min(dt * RUN_BLEND, 1)
		if rush then
			local time = clock - rush.Start
			weight = GodspeedPose.UltimateWeight(time, rush.Until - clock)
			drop = GodspeedPose.Ultimate(time, cast.Run, pose)
		end
		if skill then
			local time = clock - skill.Start
			local share = GodspeedPose.SkillWeight(time)
			local low = GodspeedPose.Skill(time, over)
			-- Q karakteri çevirmez; gövde hedefe burada döner (yürürken sadece belden yukarısı).
			local look = cast.Root.CFrame.LookVector
			local name = if walking then "UpperTorso" else "LowerTorso"
			over[name] = CFrame.Angles(0, skill.Yaw - math.atan2(-look.X, -look.Z), 0) * over[name]
			for joint, goal in over do
				pose[joint] = if rush then pose[joint]:Lerp(goal, share) else goal
			end
			drop = if rush then drop + (low - drop) * share else low
			weight = math.max(weight, share)
		end
		cast.Lower += ((if walking then 0 else 1) - cast.Lower) * math.min(dt * LEG_BLEND, 1)
		local height = SkillPose.HeightScale(cast.Character, cast.Root)
		SkillPose.Write(cast.Joints, pose, drop * height, weight, weight * cast.Lower)
	end
end

-- Parçaları ve yerlerini listelere ekler, yeni uzunluğu döner. park: görünmeyen parçanın yeri.
function GodspeedVFX.Render(now: number, parts: { BasePart }, cframes: { CFrame }, n: number, park: CFrame): number
	clock = now
	for index = #casts, 1, -1 do
		local cast = casts[index]
		local skill, rush = cast.Skill, cast.Rush
		if skill then
			if not skill.Thrown and now - skill.Start >= GodspeedPose.Throw then
				skill.Thrown = true
				throw(cast, now)
			end
			if now - skill.Start >= GodspeedPose.SkillTime then
				endBows(cast)
				cast.Skill = nil
			end
		end
		if rush and now >= rush.Until then
			endRush(cast)
		end
		local humanoid = cast.Character:FindFirstChildOfClass("Humanoid")
		local dead = humanoid ~= nil and humanoid.Health <= 0
		if cast.Root.Parent == nil or dead or (cast.Skill == nil and cast.Rush == nil) then
			finish(index)
			continue
		end
		n = renderBows(cast, now, parts, cframes, n, park)
		n = renderRush(cast, now, parts, cframes, n, park)
	end
	for index = #hits, 1, -1 do
		local hit = hits[index]
		if now >= hit.Time then
			burst(hit.At, now, hit.Size)
			hits[index] = hits[#hits]
			hits[#hits] = nil
		end
	end
	for index = #arcs, 1, -1 do
		local arc = arcs[index]
		local since = now - arc.Start
		if since >= arc.Time then
			giveBolt(arc.Bolt)
			arcs[index] = arcs[#arcs]
			arcs[#arcs] = nil
			continue
		end
		-- Ucu hedefe koşar, bir an tam parlar, titreyerek söner.
		local grown = math.clamp(since / arc.Grow, 0, 1)
		local share = math.clamp((since - arc.Grow) / (arc.Time - arc.Grow), 0, 1)
		local clear = if since < 0 then 1 else share ^ 2
		n = drawBolt(
			arc.Bolt,
			arc.From,
			arc.From:Lerp(arc.To, grown),
			arc.Wide * (1 - 0.4 * share),
			clear,
			now,
			parts,
			cframes,
			n,
			park
		)
	end
	for index = #rings, 1, -1 do
		local ring = rings[index]
		local share = (now - ring.Start) / RING_TIME
		if share >= 1 then
			SoulMesh.Give(ring.Shot)
			rings[index] = rings[#rings]
			rings[#rings] = nil
			continue
		end
		n += 1
		parts[n] = ring.Shot.Part
		if share <= 0 then
			cframes[n] = park
			continue
		end
		local wide = ring.Size * (0.25 + 0.75 * ease(share, 3))
		ring.Shot.Part.Transparency = 0.15 + 0.85 * share
		cframes[n] = SoulMesh.Place(ring.Shot, CFrame.new(ring.At), Vector3.new(wide, 5, wide))
	end
	return n
end

-- Açılış --------------------------------------------------------------------------------------------
local function newAnchor(name: string, parent: Instance, park: CFrame): Part
	local anchor = Instance.new("Part")
	anchor.Name = name
	anchor.Size = Vector3.one * 0.4
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CFrame = park
	ModelTemplate.QuietPart(anchor)
	anchor.Parent = parent
	return anchor
end

-- half: şeridin yarı boyu (stud).
local function newRibbon(
	name: string,
	half: number,
	time: number,
	clear: number,
	parent: Instance,
	park: CFrame
): Ribbon
	local anchor = newAnchor(name, parent, park)
	local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
	top.Position, bottom.Position = UP * half, UP * -half
	top.Parent, bottom.Parent = anchor, anchor
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = top, bottom
	trail.Color = ColorSequence.new(CYAN, BLUE)
	-- Başı ve sonu saydamdır, ucu sivrilir: gövdeden kopmuş keskin bir şerit gibi durmaz.
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.22, clear),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5),
		NumberSequenceKeypoint.new(0.25, 1),
		NumberSequenceKeypoint.new(1, 0),
	})
	trail.Lifetime = time
	trail.MinLength = 0.1
	trail.LightEmission = 1
	trail.LightInfluence = 0
	trail.FaceCamera = true
	trail.Enabled = false
	trail.Parent = anchor
	return { Anchor = anchor, Trail = trail }
end

local function newSparks(parent: Instance, park: CFrame): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = ColorSequence.new(WHITE, CYAN)
	emitter.LightEmission = 1
	emitter.LightInfluence = 0
	emitter.Size = NumberSequence.new(0.55, 0)
	emitter.Lifetime = NumberRange.new(0.2, 0.5)
	emitter.Speed = NumberRange.new(12, 34)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Drag = 4
	emitter.Acceleration = Vector3.new(0, -26, 0)
	emitter.Parent = newAnchor("GodspeedSparks", parent, park)
	return emitter
end

function GodspeedVFX.Init(parent: Instance, park: CFrame)
	local ultimate = Config.Souls["soul_godspeed_assassin"].Ultimate
	rushTime = (ultimate and ultimate.Duration) or rushTime
	for _ = 1, 8 do
		table.insert(sparks, newSparks(parent, park))
	end
	for _ = 1, RUSHES do
		local lamp = newAnchor("GodspeedLamp", parent, park)
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = CYAN, 16, 2.2
		light.Shadows, light.Enabled = false, false
		light.Parent = lamp
		-- Ayak altından yükselen kıvılcımlar.
		local aura = newAnchor("GodspeedAura", parent, park)
		aura.Size = Vector3.new(5, 0.4, 5)
		local rise = Instance.new("ParticleEmitter")
		rise.Enabled = false
		rise.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		rise.Color = ColorSequence.new(WHITE, CYAN)
		rise.LightEmission, rise.LightInfluence = 1, 0
		rise.Size = NumberSequence.new(0.45, 0)
		rise.Lifetime = NumberRange.new(0.4, 0.8)
		rise.Speed = NumberRange.new(6, 13)
		rise.SpreadAngle = Vector2.new(6, 6)
		rise.EmissionDirection = Enum.NormalId.Top
		rise.Shape = Enum.ParticleEmitterShape.Box
		rise.Rate = 28
		rise.Parent = aura
		local glow = Instance.new("Highlight")
		glow.Name = "GodspeedGlow"
		glow.FillColor, glow.OutlineColor = CYAN, WHITE
		glow.DepthMode = Enum.HighlightDepthMode.Occluded
		glow.Enabled = false
		glow.Parent = parent
		table.insert(wakes, {
			Hands = {
				newRibbon("GodspeedHandTrail", 0.22, 0.24, 0.35, parent, park),
				newRibbon("GodspeedHandTrail", 0.22, 0.24, 0.35, parent, park),
			},
			Body = newRibbon("GodspeedBodyTrail", 1.5, 0.5, 0.6, parent, park),
			Lamp = lamp,
			Aura = aura,
			Glow = glow,
		})
	end
	for k, kind in CORES do
		SoulMesh.Reserve(kind, BOLTS)
		SoulMesh.Reserve(GLOWS[k], BOLTS)
	end
	for k, kind in BOW_CORES do
		SoulMesh.Reserve(kind, math.ceil(BOWS * CASTERS / #BOW_CORES))
		SoulMesh.Reserve(BOW_GLOWS[k], math.ceil(BOWS * CASTERS / #BOW_CORES))
	end
	SoulMesh.Reserve("Ring", 24)
	SoulMesh.Reserve("Bead", RUSHES * (BEADS + #SHELLS))
	-- Kendi topun tam, üç arkadaşınki seyrek.
	local rays = math.ceil((CROWN + THORNS) * (1 + (RUSHES - 1) * LESS) / #RAY_CORES) + 4
	for k, kind in RAY_CORES do
		SoulMesh.Reserve(kind, rays)
		SoulMesh.Reserve(RAY_GLOWS[k], rays)
	end
	RunService.PreSimulation:Connect(applyPoses)
end

return GodspeedVFX
