--!strict
-- Pirate Hunter'ın Q ve ulti görselleri (sadece istemci, hasar yok):
--   * Charge ("PirateCharge", Q'ya basınca, oyuncuya bağlı): iki elinde ve ağzında birer kılıç
--     (assets/SoulWeapons/HunterBlade), kollar çapraz, kılıçlar dik durur; mor ve koyu kırmızı aura gitgide büyür.
--   * Dash ("PirateDash", duruş bitince, oyuncuya bağlı; Direction = yol, Radius = yolun boyu): aurayla atılır, vardığı yer
--     çatlar. Aura yol boyunca asılı kalır, düşmanlar kesilirken dağılır. Yol boyunca üç ince kesik çizgisi
--     havada asılı kalır, yerde üç oyuk açılır; düşmanlar kesilirken çizgiler çakıp kaybolur.
--   * Cut ("TripleSlash", kesilen her düşmanda bir kez): art arda inen üç paralel kesik.
--   * Spin ("PirateSpin", ultide bir kez, oyuncuya bağlı): iki tur döner, kılıçları hortumun yerine savurur.
--   * Tornado ("SwordTornado", ulti sürerken 0,3 sn'de bir; Radius = çekim alanı): kesiklerden oluşan hortum, çevresinde dönen
--     üç ışıktan kılıç (HunterGhost). Yerdeki
--     içeri dolanan çizgiler çekilen alanı gösterir.
-- Hareket Util/PirateHunterPose'da. Şekiller Util/SoulMesh, taşlar Util/SoulVfxKit havuzundan gelir.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local PirateHunterPose = require(script.Parent.PirateHunterPose)
local SkillPose = require(script.Parent.SkillPose)
local SoulMesh = require(script.Parent.SoulMesh)
local SoulVfxKit = require(script.Parent.SoulVfxKit)

type Held = { Prop: SoulVfxKit.Prop, Limb: BasePart, Grip: CFrame }
type Cast = {
	UserId: number,
	Character: Model,
	Root: BasePart,
	Joints: SkillPose.Joints,
	Lower: number, -- bacakların poz ağırlığı (yürürken 0)
	Start: number,
	Mode: PirateHunterPose.Mode,
	Yaw: number,
	Long: number, -- Q'da yolun boyu, ultide hortumun uzaklığı
	Blades: { Held },
	Arcs: { SoulMesh.Shot }, -- hilaller: sırayla renk, beyaz
	Clicked: boolean,
	Landed: boolean,
	Aura: { SoulMesh.Shot }, -- bedeni saran alev demetleri
	Edges: { SoulMesh.Shot }, -- namluları saran alevler
	Pull: { SoulMesh.Shot }, -- duruşta yerden içeri dolanan çizgiler
	Rocks: { BasePart },
	NextDust: number,
	Wisps: { SoulMesh.Shot }, -- çevresinde akan fırça darbeleri: sırayla hâle, öz
}
type Path = {
	From: Vector3,
	Yaw: number,
	Long: number,
	Start: number,
	Lines: { SoulMesh.Shot },
	Grooves: { SoulMesh.Shot },
	Haze: { SoulMesh.Shot }, -- yolda asılı kalan aura
	Wisps: { SoulMesh.Shot },
	Cracks: { SoulMesh.Shot }, -- önce vardığı yerdekiler, sonra kalktığı yerdekiler
	Bursts: { SoulMesh.Shot }, -- kalkışta ve varışta patlayan aura
	Rocks: { BasePart },
}
type Mark = {
	Frame: CFrame,
	Size: number,
	Start: number,
	Spout: SoulMesh.Shot?,
	Lines: { SoulMesh.Shot },
	Chips: { Chip },
}
type Chip = { Part: BasePart, Way: Vector3 }
type Rock = { Part: BasePart, Size: number, Phase: number, Speed: number, Out: number }
type Tornado = {
	At: Vector3,
	Radius: number,
	Start: number,
	Last: number, -- son yenilenme
	NextDust: number,
	Funnel: SoulMesh.Shot?,
	Rings: { SoulMesh.Shot }, -- beyaz kuşak ve mavi kenarı sırayla
	Sweeps: { SoulMesh.Shot }, -- aynı sırayla
	Puffs: { SoulMesh.Shot },
	Core: { SoulMesh.Shot },
	Cracks: { SoulMesh.Shot },
	Slabs: { BasePart },
	Swirls: { SoulMesh.Shot },
	Rocks: { Rock },
	Swords: { SoulVfxKit.Prop },
}

local WHITE, VIOLET = Color3.fromRGB(252, 236, 255), Color3.fromRGB(132, 34, 226)
local MAGENTA, CRIMSON = Color3.fromRGB(206, 40, 214), Color3.fromRGB(128, 0, 20)
local DEEP, INK = Color3.fromRGB(84, 14, 138), Color3.fromRGB(26, 8, 24)
-- Hortum ve ultinin savurması kendi renginde: beyaz hava, açık mavi kenar, koyu mavi gövde.
local FOAM, SKY, SEA = Color3.fromRGB(226, 240, 250), Color3.fromRGB(58, 150, 236), Color3.fromRGB(16, 62, 168)
local SMOKE, EARTH = Color3.fromRGB(150, 150, 154), Color3.fromRGB(122, 96, 70)
local ROCK = Color3.fromRGB(92, 98, 100)
local UP = Vector3.yAxis

local CASTERS, PATHS, MARKS, TORNADOES = 4, 4, 28, 3 -- aynı anda en fazla; sonrası çizilmez
local GRIP = CFrame.Angles(math.rad(-140), 0, 0)
local R6_HAND = CFrame.new(0, -1.02, 0)
-- Ağızdaki kılıç: kabzası dişlerin arasında, namlusu sağa, keskin kenarı öne (1,2 boyundaki başa göre).
local MOUTH, MOUTH_TURN, HEAD = Vector3.new(0, -0.24, -0.74), CFrame.Angles(0, 0, math.rad(-90)), 1.2
local ALONG = CFrame.Angles(-math.pi / 2, 0, 0) -- kesiğin boyu (+Y) yola
-- Dik duran kılıçlar: elin yerinde, namlu yukarı, uçları hafifçe dışa; atılırken UNLOCK sürede ele oturur.
local RAISED, UNLOCK = math.rad(7), 0.06
local AURA, AURA_WISPS = 7, 8 -- oyuncu başına
local AURA_TALL, AURA_WIDE, AURA_PERIOD = 8.5, 5.5, 0.5 -- stud, stud, sn
local HAZE_GAP, HAZE_MAX, PATH_WISPS = 5, 11, 9 -- yolda: auranın arası (stud), en çok kaç yerde (ikişer demet), darbe sayısı
local SCATTER = 0.5 -- sn; kesilme anında auranın dağılması
local CRACKS, CRACK_LONG, START_CRACKS = 11, 11, 7 -- varışta adet ve boy (stud), kalkışta adet
local PULLS, PULL_REACH = 5, 11 -- duruşta içeri dolanan çizgiler, stud
local LIFTED, FLUNG = 6, 9 -- duruşta yükselen, varışta savrulan taşlar
local GATHER = 0.08 -- sn; atılmadan hemen önce auranın içine çekilmesi
local BURSTS, BURST_TIME, BURST_TALL = 3, 0.34, 13 -- kalkış ve varış başına, sn, stud
local FLUNG_TIME, SPOUT_TIME = 0.7, 0.34 -- sn
-- Varıştaki üç kılıcın kesikleri: eğim, dönüş yönü, gecikme (sn), boy payı.
local SLASHES = {
	{ Roll = 0.62, Way = 1, Delay = 0, Size = 1 },
	{ Roll = -0.62, Way = -1, Delay = 0.035, Size = 1 },
	{ Roll = 0.04, Way = 1, Delay = 0.08, Size = 1.25 },
}
-- Yolda asılı kalan çizgiler: yana, yukarı (stud), yoldan sapma (rad).
local LINES = { Vector3.new(-1.3, 1.7, 0.02), Vector3.new(1.2, 2.7, -0.025), Vector3.new(0.1, 3.9, 0.012) }
local LINE_WIDE, HANG_WIDE = 0.7, 0.2 -- stud; çizilirken, asılı beklerken
local CLICK, GROOVE_TIME = 0.14, 0.7 -- sn; kesilirken çakma, yerdeki oyuğun kesilmeden sonra sönmesi
local ARC_RADIUS, ARC_TIME = 8, 0.34
local STAGGER, DRAW, FADE = 0.045, 0.05, 0.26 -- sn; üç kesiğin arası, çizilmesi, incelmesi
local MARK_LONG, MARK_GAP, MARK_WIDE = 4.4, 0.62, 0.32 -- yarıçapın katı
local CHIPS, CHIP_SPEED = 5, 19
local SPIN_RADIUS, THROW = 5.8, 0.24 -- stud, sn (savrulan kesiğin hortumun yerine varması)
local HOLD, DELAY, OPEN, CLOSE = 0.45, 0.2, 0.5, 0.4 -- sn; yenilenmezse kapanma, dönüş başlayana kadar bekleme, açılma, dağılma
local TALL, WIDE = 25, 21 -- stud; hortumun boyu, tepedeki çapı
local RINGS, RING_RISE = 12, 0.3 -- hortumu saran kuşaklar, saniyede yükseldiği boy payı
local SWEEPS, SWEEP_REACH, SWEEP_TIME = 5, 24, 1.5 -- gövdeden taşan geniş yaylar, stud, sn
local PUFFS, PUFF_OUT = 8, 14 -- çevrede dönen toz bulutları, stud
local SLABS, SLAB_OUT, GROUND_CRACKS = 11, 5.2, 8 -- parçalanıp kalkan zemin
local SWIRLS, SWIRL_TIME, SWIRL_SPIN = 6, 1.1, 1.8
local ROCKS, SWORDS, SWORD_SPIN = 12, 3, 5.5
local DUST_EVERY = 0.25
local SHAKE_LAND, SHAKE_CLICK, SHAKE_THROW, SHAKE_RANGE = 0.7, 0.9, 0.45, 60
local WALKING, LEG_BLEND = 1.5, 12 -- stud/sn, 1/sn

local PirateHunterVFX = {}

local blades: { SoulVfxKit.Prop } = {}
local ghosts: { SoulVfxKit.Prop } = {}
local casts: { Cast } = {}
local paths: { Path } = {}
local marks: { Mark } = {}
local tornadoes: { Tornado } = {}
local pose: { [string]: CFrame } = {}
local clock = 0
local random = Random.new()
local ease = SoulVfxKit.EaseOut

local function castTime(): number
	local skill = Config.Souls["soul_pirate_hunter"].Skill
	return if skill then skill.CastTime or 0 else 0
end

local function skillWait(): number
	local skill = Config.Souls["soul_pirate_hunter"].Skill
	return math.max(if skill then skill.FreezeTime or PirateHunterPose.Wait else PirateHunterPose.Wait, 0.1)
end

-- Q'da varıştan sonraki poz, donma süresine göre esner: silkeleme hep kesilme anına denk gelir.
local function poseTime(cast: Cast, now: number): number
	local time = now - cast.Start
	if cast.Mode ~= "Dash" or time <= PirateHunterPose.Arrive then
		return time
	end
	return PirateHunterPose.Arrive + (time - PirateHunterPose.Arrive) * PirateHunterPose.Wait / skillWait()
end

local function takeInto(list: { SoulMesh.Shot }, kind: SoulMesh.Kind, color: Color3, neon: boolean)
	local shot = SoulMesh.Take(kind, color, neon)
	if shot then
		table.insert(list, shot)
	end
end

-- Aura --------------------------------------------------------------------------------------------
-- Fırça darbesi: açık mor hâlenin içinde macenta ya da koyu kırmızı öz.
local function takeWisps(list: { SoulMesh.Shot }, count: number)
	for k = 1, count do
		takeInto(list, "Slit", if k % 2 == 0 then VIOLET else WHITE, true)
		takeInto(list, "Slit", if k % 3 == 0 then CRIMSON else MAGENTA, true)
	end
end

-- frame: darbenin ortası, boyu +Y'de. clear: saydamlık.
local function drawWisp(
	shot: SoulMesh.Shot,
	core: boolean,
	frame: CFrame,
	long: number,
	thick: number,
	clear: number
): CFrame
	shot.Part.Transparency = if core then clear else 0.5 + 0.5 * clear
	local wide = if core then thick else thick * 1.5
	return SoulMesh.Place(shot, frame, Vector3.new(wide, long * (if core then 0.94 else 1), wide * 0.5))
end

-- Bedeni saran aura: power büyüdükçe yükselir. back: atılırken alevlerin geriye yatması (0..1).
local function renderAura(
	cast: Cast,
	now: number,
	power: number,
	back: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local base = CFrame.new(cast.Root.Position) * CFrame.Angles(0, cast.Yaw, 0)
	for k, shot in cast.Aura do
		n += 1
		parts[n] = shot.Part
		if power <= 0.04 then
			cframes[n] = park
			continue
		end
		-- Demet dipten doğar, yukarı akar ve saydamlaşır; her doğuşta başka yöne bakar.
		local cycle = now / (AURA_PERIOD * (0.85 + 0.06 * k)) + k * 0.37
		local life = cycle % 1
		local tall = AURA_TALL * power * (0.7 + 0.09 * (k % 4))
		local wide = AURA_WIDE * (0.45 + 0.55 * power) * (0.75 + 0.08 * (k % 5))
		shot.Part.Transparency = 0.4
			- 0.15 * back
			+ (0.6 + 0.15 * back) * math.clamp(math.max(1 - life / 0.2, (life - 0.45) / 0.55), 0, 1)
		cframes[n] = SoulMesh.Place(
			shot,
			base
				* CFrame.new(0, -2.9 + 2.2 * back, 0)
				* CFrame.Angles(1.42 * back, 0, 0)
				* CFrame.new(0, tall * (0.3 * life - 0.1), 0)
				* CFrame.Angles(0, math.floor(cycle) * 2.4 + k + life * 0.6, 0),
			Vector3.new(wide, tall * (1 + 0.7 * back), wide)
		)
	end
	for k, shot in cast.Wisps do
		local index = math.ceil(k / 2)
		local core = k % 2 == 0
		local cycle = now * 1.5 + index * 0.381
		local life = cycle % 1
		local clear = math.clamp(math.max(1 - life / 0.25, (life - 0.6) / 0.4), 0, 1)
		n += 1
		parts[n] = shot.Part
		if power <= 0.1 or clear >= 0.95 or back > 0.5 then
			cframes[n] = park
			continue
		end
		-- Oyuncunun çevresinde yatay akar, yavaşça yükselir.
		local turn = math.floor(cycle) * 1.9 + index * 0.785 + life * 1.5
		local out = (2.6 + 1.1 * (index % 3)) * (0.6 + 0.6 * power)
		cframes[n] = drawWisp(
			shot,
			core,
			base
				* CFrame.new(0, -2.2 + 1.25 * (index % 5) + 2 * life, 0)
				* CFrame.Angles(0, turn, 0)
				* CFrame.new(0, 0, -out)
				* CFrame.Angles(0, 0, math.pi / 2 + 0.35 * math.sin(index * 2.3)),
			(4 + 0.9 * (index % 3)) * (0.4 + 0.8 * power),
			0.34 * power,
			clear
		)
	end
	return n
end

-- Oyuncu --------------------------------------------------------------------------------------------
local function finish(index: number)
	local cast = casts[index]
	SkillPose.Restore(cast.Joints)
	for _, held in cast.Blades do
		SoulVfxKit.GiveProp(blades, held.Prop)
	end
	SoulMesh.GiveAll(cast.Arcs)
	SoulMesh.GiveAll(cast.Aura)
	SoulMesh.GiveAll(cast.Wisps)
	SoulMesh.GiveAll(cast.Edges)
	SoulMesh.GiveAll(cast.Pull)
	SoulVfxKit.GiveBlocks(cast.Rocks)
	table.remove(casts, index)
end

local function hold(cast: Cast, limb: Instance?, grip: CFrame, scale: number)
	if limb and limb:IsA("BasePart") then
		local prop = SoulVfxKit.TakeProp(blades, scale)
		if prop then
			table.insert(cast.Blades, { Prop = prop, Limb = limb, Grip = grip })
		end
	end
end

local function begin(
	now: number,
	userId: number,
	root: BasePart,
	yaw: number,
	long: number,
	mode: PirateHunterPose.Mode
)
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
		Joints = SkillPose.JointsOf(character),
		Lower = 1,
		Start = now,
		Mode = mode,
		Yaw = yaw,
		Long = long,
		Blades = {},
		Arcs = {},
		Clicked = false,
		Landed = false,
		Aura = {},
		Wisps = {},
		Edges = {},
		Pull = {},
		Rocks = {},
		NextDust = now,
	}
	if character:FindFirstChild("RightHand") then
		local scale = math.clamp(root.Size.Y / 2, 0.7, 1.5)
		hold(cast, character:FindFirstChild("RightHand"), GRIP, scale)
		hold(cast, character:FindFirstChild("LeftHand"), GRIP, scale)
	else
		hold(cast, character:FindFirstChild("Right Arm"), R6_HAND * GRIP, 1)
		hold(cast, character:FindFirstChild("Left Arm"), R6_HAND * GRIP, 1)
	end
	local head = character:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		local scale = math.clamp(head.Size.Y / HEAD, 0.7, 1.5)
		hold(cast, head, CFrame.new(MOUTH * scale) * MOUTH_TURN, scale * 0.9)
	end
	if mode == "Ultimate" then
		for _ = 1, 2 do
			takeInto(cast.Arcs, "Crescent", SKY, true)
			takeInto(cast.Arcs, "Crescent", FOAM, true)
		end
	else
		for _ = 1, #SLASHES do
			takeInto(cast.Arcs, "Crescent", CRIMSON, true)
			takeInto(cast.Arcs, "Crescent", VIOLET, true)
			takeInto(cast.Arcs, "Edge", WHITE, true)
		end
		for k = 1, #cast.Blades do
			takeInto(cast.Edges, "Fire", if k == 2 then CRIMSON else VIOLET, true)
		end
		for k = 1, PULLS do
			takeInto(cast.Pull, "Swirl", if k % 2 == 0 then CRIMSON else VIOLET, true)
		end
		cast.Rocks = SoulVfxKit.TakeBlocks(LIFTED, ROCK, false)
		for k = 1, AURA do
			takeInto(cast.Aura, "Fire", if k % 3 == 0 then CRIMSON elseif k % 3 == 1 then VIOLET else DEEP, true)
		end
		takeWisps(cast.Wisps, AURA_WISPS)
	end
	table.insert(casts, cast)
end

-- yaw: baktığı yön.
function PirateHunterVFX.Charge(now: number, userId: number, root: BasePart, yaw: number)
	begin(now, userId, root, yaw, 0, "Charge")
end

-- yaw: yolun yönü, distance: boyu, groundY: yerin yüksekliği.
function PirateHunterVFX.Dash(
	now: number,
	userId: number,
	root: BasePart,
	yaw: number,
	distance: number,
	groundY: number
)
	-- Duruştaki oyuncu aynı kılıçlar ve aurayla atılır.
	local cast: Cast?
	for _, other in casts do
		if other.UserId == userId and other.Mode == "Charge" and other.Root == root then
			cast = other
		end
	end
	if cast then
		cast.Mode, cast.Start, cast.Yaw, cast.Long = "Dash", now, yaw, distance
	else
		begin(now, userId, root, yaw, distance, "Dash")
	end
	local from = Vector3.new(root.Position.X, groundY, root.Position.Z)
	SoulVfxKit.Dust(from, 12)
	SoulVfxKit.Shake(root.Position, SHAKE_THROW, SHAKE_RANGE)
	if #paths >= PATHS or distance < 2 then
		return
	end
	local path: Path = {
		From = from,
		Yaw = yaw,
		Long = distance,
		Start = now,
		Lines = {},
		Grooves = {},
		Haze = {},
		Wisps = {},
		Cracks = {},
		Bursts = {},
		Rocks = SoulVfxKit.TakeBlocks(FLUNG, ROCK, false),
	}
	for _ = 1, #LINES do
		takeInto(path.Lines, "Slit", VIOLET, true)
		takeInto(path.Lines, "Slit", WHITE, true)
		takeInto(path.Grooves, "Slit", INK, false)
	end
	for k = 1, 2 * math.clamp(math.round(distance / HAZE_GAP), 1, HAZE_MAX) do
		takeInto(path.Haze, "Fire", if k % 2 == 0 then CRIMSON elseif k % 4 == 1 then VIOLET else DEEP, true)
	end
	takeWisps(path.Wisps, PATH_WISPS)
	for k = 1, 2 * BURSTS do
		takeInto(path.Bursts, "Fire", if k % 3 == 0 then CRIMSON elseif k % 3 == 1 then VIOLET else DEEP, true)
	end
	for k = 1, CRACKS + START_CRACKS do
		takeInto(path.Cracks, "Slit", if k % 3 == 0 then MAGENTA else CRIMSON, true)
	end
	table.insert(paths, path)
end

-- yaw: hortumun yönü, distance: uzaklığı.
function PirateHunterVFX.Spin(now: number, userId: number, root: BasePart, yaw: number, distance: number)
	begin(now, userId, root, yaw, distance, "Ultimate")
end

-- Eklemler fizikten hemen önce yazılır: animasyonun o karedeki pozunun üstüne gelir.
local function applyPoses(dt: number)
	for _, cast in casts do
		local time = poseTime(cast, clock)
		local weight = PirateHunterPose.Weight(time, cast.Mode)
		local drop = PirateHunterPose.Sample(time, cast.Mode, pose)
		local velocity = cast.Root.AssemblyLinearVelocity
		local walking = Vector3.new(velocity.X, 0, velocity.Z).Magnitude > WALKING
		local dashing = cast.Mode == "Charge" or cast.Mode == "Dash" and time < PirateHunterPose.Arrive + 0.1
		if dashing then
			-- Atılma karakteri çevirmez; gövde yola burada döner.
			local look = cast.Root.CFrame.LookVector
			pose.LowerTorso = CFrame.Angles(0, cast.Yaw - math.atan2(-look.X, -look.Z), 0) * pose.LowerTorso
		end
		cast.Lower += ((if walking then 0 else 1) - cast.Lower) * math.min(dt * LEG_BLEND, 1)
		local lower = cast.Lower
		if dashing then
			cast.Lower, lower = 1, 1
		elseif cast.Mode == "Ultimate" and time < PirateHunterPose.Thrown then
			lower = 1 -- dönüş belden başlar; yürürken de tamamlanır
		end
		local height = SkillPose.HeightScale(cast.Character, cast.Root)
		SkillPose.Write(cast.Joints, pose, drop * height, weight, weight * lower)
	end
end

-- Atılırken önünü yaran iki hilal, varınca art arda açılan üç kesik.
local function renderSlashes(
	cast: Cast,
	time: number,
	facing: CFrame,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	for k, shot in cast.Arcs do
		local slash = SLASHES[math.ceil(k / 3)]
		local layer = (k - 1) % 3 -- koyu kırmızı, mor, beyaz ağız
		n += 1
		parts[n] = shot.Part
		cframes[n] = park
		if cast.Mode ~= "Dash" or slash == nil then
			continue
		end
		local since = time - PirateHunterPose.Arrive + 0.05 - slash.Delay
		local share = since / ARC_TIME
		if share > 0 and share < 1 then
			local size = ARC_RADIUS * slash.Size * (0.55 + 0.45 * ease(share * 2.2, 3)) * (1 - 0.045 * layer)
			if layer == 2 then
				size = ARC_RADIUS * slash.Size * (0.55 + 0.45 * ease(share * 2.2, 3)) * 1.01
			end
			-- Kırmızı en geç söner: kesiğin arkasında kalan iz.
			local clear =
				math.clamp((share - (if layer == 0 then 0.5 else 0.25)) / (if layer == 0 then 0.5 else 0.45), 0, 1)
			shot.Part.Transparency = if layer == 2 then clear else 0.15 + 0.85 * clear
			if clear < 0.97 then
				cframes[n] = SoulMesh.Place(
					shot,
					facing
						* CFrame.new(0, 0.2, 1)
						* CFrame.Angles(0, 0, slash.Roll)
						* CFrame.Angles(0, slash.Way * (1 - 1.5 * ease(share * 1.8, 2) - 0.12 * layer), 0),
					Vector3.new(size, size, size)
				)
			end
		elseif time > 0.02 and since <= 0 and time < PirateHunterPose.Arrive - 0.04 and slash.Roll ~= 0.04 then
			local size = 4.6 - 0.2 * layer
			shot.Part.Transparency = 0.2 + 0.15 * layer
			cframes[n] = SoulMesh.Place(
				shot,
				facing * CFrame.new(0, 0, -0.4 + 0.25 * layer) * CFrame.Angles(0, 0, slash.Roll * 1.27 + time * 9),
				Vector3.new(size * 0.8, size, size * 1.25)
			)
		end
	end
	return n
end

local function renderCast(
	cast: Cast,
	now: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local time = poseTime(cast, now)
	local ultimate = cast.Mode == "Ultimate"
	local raised = if cast.Mode == "Charge"
		then ease(time / PirateHunterPose.Crossed, 2)
		elseif cast.Mode == "Dash" then 1 - time / UNLOCK
		else 0
	for k, held in cast.Blades do
		local frame = held.Limb.CFrame * held.Grip
		if raised > 0 and k <= 2 then
			-- Sağ el solda durur: uçlar dışa açılır.
			local up = CFrame.new(frame.Position)
				* CFrame.Angles(0, cast.Yaw, 0)
				* CFrame.Angles(0, 0, if k == 1 then RAISED else -RAISED)
			frame = frame:Lerp(up, math.min(raised, 1))
		end
		n += 1
		parts[n], cframes[n] = held.Prop.Root, frame
		local flame = cast.Edges[k]
		if flame then
			-- Namluyu dipten uca saran ince alev; duruşta büyür, kesikten sonra söner.
			local heat = if cast.Mode == "Charge"
				then math.clamp(time / math.max(castTime(), 0.1), 0, 1)
				else 1 - math.clamp((time - PirateHunterPose.Arrive - 0.15) / 0.2, 0, 1)
			n += 1
			parts[n] = flame.Part
			if heat <= 0.1 then
				cframes[n] = park
			else
				flame.Part.Transparency = 0.35
				local broad = 1.5 * heat * (0.85 + 0.15 * math.sin(now * 38 + k * 2))
				cframes[n] = SoulMesh.Place(
					flame,
					frame * CFrame.new(0, 0.7, 0.1) * CFrame.Angles(0, math.floor(now / 0.07) * 1.9, 0),
					Vector3.new(broad * 0.7, 5.4 * heat, broad)
				)
			end
		end
	end
	if #cast.Aura > 0 then
		local power, back = 0, 0
		if cast.Mode == "Charge" then
			-- Nabız atarak büyür, atılmadan hemen önce içine çekilir.
			local total = math.max(castTime(), 0.1)
			local share = math.clamp(time / total, 0, 1)
			power = 0.2 + 0.95 * share ^ 1.5 + 0.1 * share * math.sin(time * 34)
			power *= 1 - 0.55 * math.clamp((time - total + GATHER) / GATHER, 0, 1)
			if now >= cast.NextDust then
				cast.NextDust = now + 0.12
				SoulVfxKit.Dust(cast.Root.Position - UP * 2.8, 3)
			end
		else
			power = 1 - math.clamp((time - PirateHunterPose.Arrive) / 0.25, 0, 1)
			back = math.clamp(time / 0.05, 0, 1) * (1 - math.clamp((time - PirateHunterPose.Arrive) / 0.08, 0, 1))
		end
		n = renderAura(cast, now, power, back, parts, cframes, n, park)
	end
	local here = CFrame.new(cast.Root.Position)
	local charging = if cast.Mode == "Charge" then math.clamp(time / math.max(castTime(), 0.1), 0, 1) else 0
	for k, shot in cast.Pull do
		-- Yerdeki güç ayaklarına toplanır.
		local life = (time / 0.4 + k / PULLS) % 1
		n += 1
		parts[n] = shot.Part
		if charging <= 0 then
			cframes[n] = park
			continue
		end
		shot.Part.Transparency = math.clamp(math.max(1 - life / 0.3, (life - 0.75) / 0.25), 0.1, 1)
		local size = PULL_REACH * (1 - 0.75 * life) * (0.6 + 0.4 * charging)
		cframes[n] = SoulMesh.Place(
			shot,
			here * CFrame.new(0, -2.85 + 0.02 * k, 0) * CFrame.Angles(0, k * 2.4 + time * 5, 0),
			Vector3.new(size, size, size)
		)
	end
	for k, part in cast.Rocks do
		local size = 0.35 + 0.14 * (k % 4)
		n += 1
		parts[n] = part
		if charging <= 0 then
			cframes[n] = park
			continue
		end
		SoulVfxKit.Fit(part, Vector3.new(size, size * 0.8, size * 1.2))
		cframes[n] = here
			* CFrame.Angles(0, k * 1.05 + time * 0.8, 0)
			* CFrame.new(0, -3.2 + (1.6 + 0.8 * (k % 3)) * charging ^ 1.4, 3 + 0.7 * (k % 3))
			* CFrame.Angles(time * 3 + k, time * 2, k)
	end
	local facing = here * CFrame.Angles(0, cast.Yaw, 0)
	if cast.Mode == "Dash" and not cast.Landed and time >= PirateHunterPose.Arrive - 0.02 then
		cast.Landed = true
		SoulVfxKit.Shake(cast.Root.Position, SHAKE_LAND, SHAKE_RANGE)
		SoulVfxKit.Dust(cast.Root.Position - UP * 2.8, 22)
		SoulVfxKit.Flash(now, cast.Root.Position, 1.6)
	end
	if
		cast.Mode ~= "Charge"
		and not cast.Clicked
		and time >= (if ultimate then PirateHunterPose.Thrown else PirateHunterPose.Arrive + PirateHunterPose.Wait)
	then
		cast.Clicked = true
		SoulVfxKit.Shake(cast.Root.Position, if ultimate then SHAKE_THROW else SHAKE_CLICK, SHAKE_RANGE)
		if ultimate then
			SoulVfxKit.Dust(cast.Root.Position - UP * 2.8, 8)
		else
			-- Kılıcın ucundaki parıltı.
			local held = cast.Blades[1]
			if held then
				SoulVfxKit.Flash(now, (held.Limb.CFrame * held.Grip * CFrame.new(0, 3.6, 0)).Position, 0.9)
			end
		end
	end
	if not ultimate then
		return renderSlashes(cast, time, facing, parts, cframes, n, park)
	end
	for k, shot in cast.Arcs do
		local pair = math.ceil(k / 2) -- 1, 2
		local under = k % 2 == 1
		local size, frame, clear = 0, park, 1
		do
			local spin = (time - PirateHunterPose.SpinFrom) / (PirateHunterPose.SpinTo - PirateHunterPose.SpinFrom)
			if spin > 0 and spin < 1 then
				-- Kılıçların arkasında dönen iki hilal; her turda biraz genişler.
				size = SPIN_RADIUS * (0.75 + 0.45 * spin)
				frame = facing
					* CFrame.Angles(0, 4 * math.pi * spin + pair * math.pi - (if under then 0.25 else 0), 0)
					* CFrame.Angles(0, 0, if pair == 1 then 0.16 else -0.16)
				clear = 0.1 + 0.7 * math.max(spin - 0.75, 0) * 4
			elseif time >= PirateHunterPose.Thrown then
				-- Son savurma: çapraz iki kesik hortumun yerine uçar.
				local share = (time - PirateHunterPose.Thrown) / THROW
				if share < 1 then
					size = 4 + 4 * share
					frame = facing
						* CFrame.new(0, 0.6, -math.max(cast.Long - size, 0) * share)
						* CFrame.Angles(0, 0, if pair == 1 then 0.9 else -0.9)
					clear = 0.05 + 0.95 * math.max(share - 0.6, 0) / 0.4
				end
			end
		end
		n += 1
		parts[n] = shot.Part
		if size > 0 and clear < 0.97 then
			shot.Part.Transparency = if under then 0.3 + 0.7 * clear else clear
			local wide = if under then size * 1.06 else size * 0.98
			cframes[n] = SoulMesh.Place(shot, frame, Vector3.new(wide, wide * (if under then 1 else 1.3), wide))
		else
			cframes[n] = park
		end
	end
	return n
end

-- Yol çizgileri --------------------------------------------------------------------------------------
local function renderPath(
	path: Path,
	now: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local age = now - path.Start
	local click = PirateHunterPose.Arrive + skillWait()
	local open = math.clamp(age / PirateHunterPose.Arrive, 0.02, 1)
	local base = CFrame.new(path.From) * CFrame.Angles(0, path.Yaw, 0)
	-- Çizilirken kalın, sonra kıl gibi asılı; kesilme anında çakar.
	local burst = math.clamp((age - click) / CLICK, 0, 1)
	local settle = ease((age - PirateHunterPose.Arrive * 0.8) / 0.18, 2)
	local wide = LINE_WIDE + (HANG_WIDE - LINE_WIDE) * settle
	if age >= click then
		wide = LINE_WIDE * 1.5 * (1 - burst)
	end
	wide *= math.min(path.Long * open / 18, 1) -- çizgi kısayken şişman durmasın
	for k, shot in path.Lines do
		local line = LINES[math.ceil(k / 2)]
		local under = k % 2 == 1
		local thick = if under then wide * 1.9 else wide * 0.75
		n += 1
		parts[n] = shot.Part
		if wide <= 0.03 then
			cframes[n] = park
			continue
		end
		shot.Part.Transparency = if under then 0.45 else 0
		cframes[n] = SoulMesh.Place(
			shot,
			base
				* CFrame.new(line.X, line.Y, 0)
				* CFrame.Angles(0, line.Z, 0)
				* CFrame.new(0, 0, -path.Long * open / 2)
				* ALONG,
			Vector3.new(thick * 0.7, path.Long * open * (if under then 1 else 1.04), thick)
		)
	end
	-- Aura oyuncunun geçtiği yerden başlar, asılı kalır; kesilme anında yanlara dağılıp yükselir.
	local gone = math.clamp((age - click) / SCATTER, 0, 1)
	local sites = #path.Haze / 2
	for k, shot in path.Haze do
		local share = (math.ceil(k / 2) - 0.5) / sites
		local since = age - share * PirateHunterPose.Arrive
		local power = ease(since / 0.12, 2)
		n += 1
		parts[n] = shot.Part
		if since <= 0 or gone >= 0.97 then
			cframes[n] = park
			continue
		end
		local red = k % 2 == 0
		local cycle = age / 0.55 + k * 0.29
		local life = cycle % 1
		local flow = math.clamp(math.max(1 - life / 0.2, (life - 0.5) / 0.5), 0, 1)
		shot.Part.Transparency = 0.25 + 0.75 * math.max(flow, gone)
		local tall = (if red then 5 else 7) * power * (1 + 0.8 * gone)
		local broad = (if red then 4.4 else 5.4) * (0.6 + 0.4 * power) * (1 + 0.9 * gone)
		local side = (if k % 4 < 2 then 1 else -1) * (0.7 + 3.5 * ease(gone, 2))
		cframes[n] = SoulMesh.Place(
			shot,
			base
				* CFrame.new(side, 0.1 + tall * 0.3 * life + 2 * gone, -path.Long * share)
				* CFrame.Angles(0.5 * (1 - gone), 0, 0)
				* CFrame.Angles(0, math.floor(cycle) * 2.4 + k, 0),
			Vector3.new(broad, tall, broad)
		)
	end
	for k, shot in path.Wisps do
		local index = math.ceil(k / 2)
		local share = (index - 0.5) / PATH_WISPS
		local since = age - share * PirateHunterPose.Arrive
		n += 1
		parts[n] = shot.Part
		if since <= 0 or gone >= 0.95 then
			cframes[n] = park
			continue
		end
		-- Yol yönünde uzanan darbeler; beklerken yavaşça süzülür, dağılırken savrulur.
		local away = if index % 2 == 0 then 1 else -1
		cframes[n] = drawWisp(
			shot,
			k % 2 == 0,
			base
				* CFrame.new(
					away * (1.6 + 0.5 * (index % 3) + 5 * ease(gone, 2)),
					1 + 1.1 * (index % 4) + since * 0.8 + 2 * gone,
					-path.Long * share - 2 * since
				)
				* CFrame.Angles(0, away * (0.12 + 0.9 * gone), 0.4 * away)
				* ALONG,
			7 * ease(since / 0.1, 2) * (1 - 0.4 * gone),
			0.75 * (1 - 0.6 * gone),
			gone
		)
	end
	local landing = age - PirateHunterPose.Arrive + 0.02
	for k, shot in path.Cracks do
		-- Vardığı yerde öne doğru yelpaze, kalktığı yerde çepeçevre açılan yarıklar.
		local arrived = k <= CRACKS
		local since = if arrived then landing else age
		n += 1
		parts[n] = shot.Part
		if since <= 0 or gone >= 0.95 then
			cframes[n] = park
			continue
		end
		local crack = ease(since / 0.09, 2)
		local long = (if arrived then CRACK_LONG else 6) * (0.55 + 0.45 * math.sin(k * 2.7) ^ 2) * crack
		local turn = if arrived
			then (k - (CRACKS + 1) / 2) * 0.36 + 0.12 * math.sin(k * 5)
			else (k - CRACKS) * 6.283 / START_CRACKS
		shot.Part.Transparency = 0.1 + 0.9 * gone
		cframes[n] = SoulMesh.Place(
			shot,
			base
				* CFrame.new(0, 0.05, if arrived then -path.Long else 0)
				* CFrame.Angles(0, turn, 0)
				* CFrame.new(0, 0, -0.8 - long / 2)
				* ALONG,
			Vector3.new(0.75, long, 0.12)
		)
	end
	for k, shot in path.Bursts do
		-- Kalkışta ve varışta yerden fışkırıp sönen aura.
		local arrived = k > BURSTS
		local share = (if arrived then landing else age) / BURST_TIME
		n += 1
		parts[n] = shot.Part
		if share <= 0 or share >= 0.97 then
			cframes[n] = park
			continue
		end
		local grow = ease(share * 1.6, 3)
		local tall = BURST_TALL * grow * (if arrived then 1 else 0.6) * (1 - 0.14 * (k % BURSTS))
		local girth = (5 + 2.5 * (k % BURSTS)) * (0.5 + 0.7 * grow)
		shot.Part.Transparency = 0.2 + 0.8 * math.clamp((share - 0.3) / 0.7, 0, 1)
		cframes[n] = SoulMesh.Place(
			shot,
			base * CFrame.new(0, 0, if arrived then -path.Long else 0) * CFrame.Angles(0, k * 2.1 + share, 0),
			Vector3.new(girth, tall, girth)
		)
	end
	for k, part in path.Rocks do
		local since = landing
		n += 1
		parts[n] = part
		if since <= 0 or since >= FLUNG_TIME then
			cframes[n] = park
			continue
		end
		local size = (0.45 + 0.17 * (k % 4)) * math.min((FLUNG_TIME - since) * 6, 1)
		SoulVfxKit.Fit(part, Vector3.new(size, size * 0.8, size * 1.2))
		-- Öne ve yanlara savrulup düşer.
		cframes[n] = base
			* CFrame.new(0, 0, -path.Long)
			* CFrame.Angles(0, (k - (FLUNG + 1) / 2) * 0.42, 0)
			* CFrame.new(
				0,
				0.3 + math.max((13 + 2 * (k % 3)) * since - 24 * since * since, 0),
				-2 - (12 + 3 * (k % 4)) * since
			)
			* CFrame.Angles(since * 11 + k, since * 8, k)
	end
	local left = 1 - math.clamp((age - click) / GROOVE_TIME, 0, 1)
	for k, shot in path.Grooves do
		local line = LINES[k]
		n += 1
		parts[n] = shot.Part
		if left <= 0.03 then
			cframes[n] = park
			continue
		end
		shot.Part.Transparency = 1 - 0.85 * left
		cframes[n] = SoulMesh.Place(
			shot,
			base
				* CFrame.new(line.X * 1.1, 0.03, 0)
				* CFrame.Angles(0, line.Z, 0)
				* CFrame.new(0, 0, -path.Long * open / 2)
				* ALONG,
			Vector3.new(0.45, path.Long * open, 0.08)
		)
	end
	return n
end

-- Üçlü kesik ----------------------------------------------------------------------------------------
-- at: düşmanın ayağının altı, radius: kesiğin yarıçapı.
function PirateHunterVFX.Cut(now: number, at: Vector3, radius: number)
	if #marks >= MARKS then
		return
	end
	local mark: Mark = {
		Frame = CFrame.new(at + UP * radius * 0.75)
			* CFrame.Angles(0, random:NextNumber(0, 6.28), 0)
			* CFrame.Angles(0, 0, (if random:NextNumber() < 0.5 then 1 else -1) * random:NextNumber(0.7, 1.05)),
		Size = radius,
		Start = now,
		Spout = SoulMesh.Take("Fire", if random:NextNumber() < 0.6 then CRIMSON else VIOLET, true),
		Lines = {},
		Chips = {},
	}
	for k = 1, 3 do
		takeInto(mark.Lines, "Slit", if k == 2 then CRIMSON else VIOLET, true)
		takeInto(mark.Lines, "Slit", WHITE, true)
	end
	for _ = 1, CHIPS do
		local part = SoulVfxKit.Take("Spike", if random:NextNumber() < 0.6 then CRIMSON else MAGENTA, true)
		if part then
			local way = Vector3.new(random:NextNumber(-1, 1), random:NextNumber(0.1, 1), random:NextNumber(-1, 1))
			table.insert(mark.Chips, { Part = part, Way = way.Unit })
		end
	end
	table.insert(marks, mark)
end

local function freeMark(index: number)
	local mark = marks[index]
	SoulMesh.GiveAll(mark.Lines)
	SoulMesh.Give(mark.Spout)
	for _, chip in mark.Chips do
		SoulVfxKit.Give("Spike", chip.Part)
	end
	marks[index] = marks[#marks]
	marks[#marks] = nil
end

local function renderMark(
	mark: Mark,
	now: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local age = now - mark.Start
	local long = mark.Size * MARK_LONG
	local spout = mark.Spout
	if spout then
		-- Kesilen düşmandan yukarı fışkıran aura.
		local share = (age - STAGGER) / SPOUT_TIME
		n += 1
		parts[n] = spout.Part
		if share <= 0 or share >= 0.97 then
			cframes[n] = park
		else
			local grow = ease(share * 1.8, 3)
			spout.Part.Transparency = 0.15 + 0.85 * math.clamp((share - 0.25) / 0.75, 0, 1)
			cframes[n] = SoulMesh.Place(
				spout,
				CFrame.new(mark.Frame.Position - UP * mark.Size * 0.75) * CFrame.Angles(0, mark.Start * 7 + share, 0),
				Vector3.new(mark.Size * 1.3, mark.Size * 2.6 * grow, mark.Size * 1.3)
			)
		end
	end
	for k, shot in mark.Lines do
		local row = math.ceil(k / 2)
		local under = k % 2 == 1
		local since = age - (row - 1) * STAGGER
		local drawn = math.clamp(since / DRAW, 0, 1)
		local thin = 1 - math.clamp((since - DRAW) / FADE, 0, 1) ^ 0.7
		n += 1
		parts[n] = shot.Part
		if since <= 0 or thin <= 0.03 then
			cframes[n] = park
			continue
		end
		shot.Part.Transparency = if under then 0.25 else 0
		local size = if row == 2 then long * 1.15 else long
		local thick = mark.Size * MARK_WIDE * thin * (if under then 1.9 else 0.8)
		-- Kesik bir uçtan ötekine iner: +Y'deki ucu sabit, öbürü uzar.
		cframes[n] = SoulMesh.Place(
			shot,
			mark.Frame * CFrame.new((row - 2) * mark.Size * MARK_GAP, size / 2 * (1 - drawn), 0),
			Vector3.new(thick, size * drawn, thick)
		)
	end
	local share = age / (DRAW + FADE + 2 * STAGGER)
	for _, chip in mark.Chips do
		n += 1
		parts[n] = chip.Part
		if share >= 0.95 then
			cframes[n] = park
			continue
		end
		local size = Vector3.new(0.22 * (1 - share), 1.3 * (1 - share), 0.22 * (1 - share))
		SoulVfxKit.Fit(chip.Part, size)
		cframes[n] = SoulVfxKit.SpikeCFrame(
			mark.Frame.Position + chip.Way * (0.6 + CHIP_SPEED * 0.3 * ease(share, 2)),
			SoulMesh.Aim(Vector3.zero, chip.Way, UP).Rotation,
			size
		)
	end
	return n
end

-- Hortum --------------------------------------------------------------------------------------------
function PirateHunterVFX.Tornado(now: number, at: Vector3, radius: number)
	for _, tornado in tornadoes do
		if (tornado.At - at).Magnitude < 1 and now - tornado.Last <= HOLD then
			tornado.Last = now
			return
		end
	end
	if #tornadoes >= TORNADOES then
		return
	end
	local tornado: Tornado = {
		At = at,
		Radius = radius,
		Start = now,
		Last = now,
		NextDust = now,
		Funnel = SoulMesh.Take("Funnel", SEA, true),
		Rings = {},
		Sweeps = {},
		Puffs = {},
		Core = {},
		Cracks = {},
		Slabs = SoulVfxKit.TakeBlocks(SLABS, EARTH, false),
		Swirls = {},
		Rocks = {},
		Swords = {},
	}
	for _ = 1, RINGS do
		takeInto(tornado.Rings, "Coil", FOAM, true)
		takeInto(tornado.Rings, "CoilRim", SKY, true)
	end
	for _ = 1, SWEEPS do
		takeInto(tornado.Sweeps, "Sweep", FOAM, true)
		takeInto(tornado.Sweeps, "SweepRim", SKY, true)
	end
	for _ = 1, PUFFS do
		takeInto(tornado.Puffs, "Puff", SMOKE, false)
	end
	takeInto(tornado.Core, "Puddle", SKY, true)
	takeInto(tornado.Core, "Puddle", FOAM, true)
	for _ = 1, GROUND_CRACKS do
		takeInto(tornado.Cracks, "Slit", INK, false)
	end
	for k = 1, SWIRLS do
		takeInto(tornado.Swirls, "Swirl", if k % 2 == 0 then FOAM else SKY, true)
	end
	for k = 1, ROCKS do
		local part = SoulVfxKit.Take("Block", ROCK, false)
		if part then
			table.insert(tornado.Rocks, {
				Part = part,
				Size = random:NextNumber(0.4, 1.1),
				Phase = k / ROCKS,
				Speed = random:NextNumber(0.45, 0.8),
				Out = random:NextNumber(1, 1.35),
			})
		end
	end
	for _ = 1, SWORDS do
		local prop = SoulVfxKit.TakeProp(ghosts, 1.8)
		if prop then
			table.insert(tornado.Swords, prop)
		end
	end
	SoulVfxKit.Dust(at, 14)
	table.insert(tornadoes, tornado)
end

local function freeTornado(index: number)
	local tornado = tornadoes[index]
	SoulMesh.Give(tornado.Funnel)
	SoulMesh.GiveAll(tornado.Rings)
	SoulMesh.GiveAll(tornado.Sweeps)
	SoulMesh.GiveAll(tornado.Puffs)
	SoulMesh.GiveAll(tornado.Core)
	SoulMesh.GiveAll(tornado.Cracks)
	SoulVfxKit.GiveBlocks(tornado.Slabs)
	SoulMesh.GiveAll(tornado.Swirls)
	for _, rock in tornado.Rocks do
		SoulVfxKit.Give("Block", rock.Part)
	end
	for _, prop in tornado.Swords do
		SoulVfxKit.GiveProp(ghosts, prop)
	end
	tornadoes[index] = tornadoes[#tornadoes]
	tornadoes[#tornadoes] = nil
end

-- Hortumun share yüksekliğindeki yarıçapı (Util/SoulMesh Funnel ile aynı kavis).
local function reach(share: number): number
	return WIDE * (0.07 + 0.43 * share ^ 1.4)
end

local function renderTornado(
	tornado: Tornado,
	now: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local age = now - tornado.Start
	local grown = ease((age - DELAY) / OPEN, 3)
	-- Biterken yanlara dağılıp saydamlaşır.
	local gone = math.clamp((now - tornado.Last - HOLD) / CLOSE, 0, 1)
	local tall = TALL * grown * (1 - 0.35 * gone)
	local spread = (0.35 + 0.65 * grown) * (1 + 0.7 * gone)
	local base = CFrame.new(tornado.At)
	if gone == 0 and now >= tornado.NextDust then
		tornado.NextDust = now + DUST_EVERY
		SoulVfxKit.Dust(tornado.At, 4)
	end
	local funnel = tornado.Funnel
	if funnel then
		n += 1
		parts[n] = funnel.Part
		funnel.Part.Transparency = gone
		local girth = WIDE * 0.86 * spread
		cframes[n] = if gone >= 0.97
			then park
			else SoulMesh.Place(
				funnel,
				base * CFrame.Angles(0, age * 6, 0),
				Vector3.new(girth, tall * 0.94, girth)
			)
	end
	for index, shot in tornado.Rings do
		-- Kuşaklar yükselir; her birinin eğimi, hızı ve boyu farklıdır.
		local k, rim = math.ceil(index / 2), index % 2 == 0
		local life = (age * RING_RISE + k / RINGS) % 1
		local clear = math.max((life - 0.86) / 0.14, gone)
		n += 1
		parts[n] = shot.Part
		if clear >= 0.97 then
			cframes[n] = park
			continue
		end
		shot.Part.Transparency = math.max(clear, 0)
		local size = (reach(life) * (1.06 + 0.14 * math.sin(k * 2.1)) * spread + 0.5) * math.min(life / 0.08, 1)
		local high = (0.8 + 1.8 * life) * (1 + 0.25 * math.sin(k * 3.7)) * grown
		local lean = 0.1 + 0.16 * life
		cframes[n] = SoulMesh.Place(
			shot,
			base
				* CFrame.new(
					life * 1.3 * math.sin(age * 1.7 + life * 4),
					0.4 + tall * life,
					life * 1.3 * math.cos(age * 1.7 + life * 4)
				)
				* CFrame.Angles(lean * math.sin(k * 1.7 + age), 0, lean * math.cos(k * 2.3 + age * 0.8))
				* CFrame.Angles(0, age * (9 + 2.5 * math.sin(k * 5)) + k * 2.4, 0),
			Vector3.new(size, high, if rim then size * 0.995 else size)
		)
	end
	for index, shot in tornado.Sweeps do
		-- Gövdeden kopup açılarak dışarı savrulan yaylar.
		local k, rim = math.ceil(index / 2), index % 2 == 0
		local life = (age / SWEEP_TIME + k * 0.618) % 1
		local clear = math.clamp(math.max(1 - life / 0.2, (life - 0.65) / 0.35, gone, 1 - grown), 0, 1)
		n += 1
		parts[n] = shot.Part
		if clear >= 0.97 then
			cframes[n] = park
			continue
		end
		shot.Part.Transparency = if rim then 0.1 + 0.9 * clear else clear
		local size = SWEEP_REACH * (0.6 + 0.4 * life) * (0.75 + 0.25 * math.sin(k * 2.9) ^ 2)
		cframes[n] = SoulMesh.Place(
			shot,
			base
				* CFrame.new(0, tall * (0.08 + 0.13 * k), 0)
				* CFrame.Angles(0.22 * math.sin(k * 1.9), 0, 0.22 * math.cos(k * 2.6))
				* CFrame.Angles(0, k * 1.26 + age * 4.5, 0),
			Vector3.new(size, 11 + 2 * (k % 3), size)
		)
	end
	for k, shot in tornado.Puffs do
		local size = (2.5 + 1.3 * math.sin(k * 2.3) ^ 2) * grown * (1 + 0.5 * gone)
		n += 1
		parts[n] = shot.Part
		if grown <= 0.05 or gone >= 0.9 then
			cframes[n] = park
			continue
		end
		shot.Part.Transparency = 0.25 + 0.75 * gone
		cframes[n] = SoulMesh.Place(
			shot,
			base
				* CFrame.Angles(0, k * 6.283 / PUFFS + age * 1.5, 0)
				* CFrame.new(0, -0.6, PUFF_OUT * (0.8 + 0.3 * math.sin(k * 4.1) ^ 2) * spread)
				* CFrame.Angles(0, k * 1.9, 0),
			Vector3.new(size, size * (0.75 + 0.1 * math.sin(age * 4 + k)), size)
		)
	end
	for k, shot in tornado.Core do
		-- Dipteki parlak öz.
		local size = (if k == 1 then 13 else 8) * grown * (1 - gone) * (1 + 0.06 * math.sin(age * 17 + k))
		n += 1
		parts[n] = shot.Part
		cframes[n] = if size < 0.2
			then park
			else SoulMesh.Place(
				shot,
				base * CFrame.new(0, 0.05 * k, 0) * CFrame.Angles(0, k + age * 2, 0),
				Vector3.new(size, 2, size)
			)
	end
	for k, shot in tornado.Cracks do
		local long = (7 + 4 * math.sin(k * 2.7) ^ 2) * grown
		n += 1
		parts[n] = shot.Part
		if long < 0.2 or gone >= 0.97 then
			cframes[n] = park
			continue
		end
		shot.Part.Transparency = gone
		cframes[n] = SoulMesh.Place(
			shot,
			base
				* CFrame.Angles(0, k * 6.283 / GROUND_CRACKS + 0.2 * math.sin(k * 5), 0)
				* CFrame.new(0, 0.04, -4 - long / 2)
				* ALONG,
			Vector3.new(1, long, 0.1)
		)
	end
	for k, part in tornado.Slabs do
		-- Kırılıp dışa yatan zemin parçaları.
		local size = (1.7 + 1.1 * math.sin(k * 3.3) ^ 2) * grown * (1 - gone)
		n += 1
		parts[n] = part
		if size < 0.1 then
			cframes[n] = park
			continue
		end
		SoulVfxKit.Fit(part, Vector3.new(size * 1.3, size * 0.45, size))
		cframes[n] = base
			* CFrame.Angles(0, k * 6.283 / SLABS + 0.15 * math.sin(k * 7), 0)
			* CFrame.new(0, 0.25 * size, SLAB_OUT + 1.4 * math.sin(k * 5.1))
			* CFrame.Angles(-0.65 - 0.25 * math.sin(k * 2.2), 0.4 * math.sin(k * 4), 0.2 * math.cos(k * 3))
	end
	for k, shot in tornado.Swirls do
		local life = (age / SWIRL_TIME + k * 0.618) % 1
		local clear = math.clamp(math.max(1 - life / 0.25, (life - 0.7) / 0.3, gone, 1 - grown), 0, 1)
		n += 1
		parts[n] = shot.Part
		if clear >= 0.97 then
			cframes[n] = park
			continue
		end
		shot.Part.Transparency = 0.15 + 0.85 * clear
		local size = tornado.Radius * (1 - 0.72 * life ^ 1.3)
		cframes[n] = SoulMesh.Place(
			shot,
			base * CFrame.new(0, 0.12 + 0.02 * k, 0) * CFrame.Angles(0, k * 2.4 + age * SWIRL_SPIN + 1.6 * life ^ 2, 0),
			Vector3.new(size, size, size)
		)
	end
	for _, rock in tornado.Rocks do
		local life = (age * rock.Speed + rock.Phase) % 1
		local size = rock.Size * math.min(life * 6, (1 - life) * 6, 1) * (1 - gone) * grown
		n += 1
		parts[n] = rock.Part
		if size < 0.08 then
			cframes[n] = park
			continue
		end
		SoulVfxKit.Fit(rock.Part, Vector3.new(size, size * 0.8, size * 1.1))
		cframes[n] = base
			* CFrame.Angles(0, age * 7 * (1.2 - 0.5 * life) + rock.Phase * 25, 0)
			* CFrame.new(0, tall * life * 0.85, reach(life) * spread * rock.Out + 1)
			* CFrame.Angles(age * 5 + rock.Phase * 9, age * 3, 0)
	end
	for k, prop in tornado.Swords do
		n += 1
		parts[n] = prop.Root
		if grown < 0.4 or gone > 0.25 then
			cframes[n] = park
			continue
		end
		-- Üç hayalet kılıç, ucu gidiş yönünde, hortumun üç katında döner.
		local share = 0.2 + 0.24 * k
		cframes[n] = base
			* CFrame.Angles(0, age * SWORD_SPIN + k * 2.09, 0)
			* CFrame.new(0, tall * share, reach(share) * spread + 2.6)
			* CFrame.Angles(0, 0, -math.pi / 2)
			* CFrame.Angles(0, -math.pi / 2, 0)
			* CFrame.new(0, -3, 0)
	end
	return n
end

-- Parçaları ve yerlerini listelere ekler, yeni uzunluğu döner. park: görünmeyen parçanın yeri.
function PirateHunterVFX.Render(now: number, parts: { BasePart }, cframes: { CFrame }, n: number, park: CFrame): number
	clock = now
	for index = #casts, 1, -1 do
		local cast = casts[index]
		local humanoid = cast.Character:FindFirstChildOfClass("Humanoid")
		local dead = humanoid ~= nil and humanoid.Health <= 0
		local total = if cast.Mode == "Charge"
			then castTime() + 0.4
			elseif cast.Mode == "Ultimate" then PirateHunterPose.UltimateTime
			else PirateHunterPose.SkillTime
		if cast.Root.Parent == nil or dead or poseTime(cast, now) >= total then
			finish(index)
		else
			n = renderCast(cast, now, parts, cframes, n, park)
		end
	end
	for index = #paths, 1, -1 do
		local path = paths[index]
		if now - path.Start >= PirateHunterPose.Arrive + skillWait() + GROOVE_TIME then
			SoulMesh.GiveAll(path.Lines)
			SoulMesh.GiveAll(path.Grooves)
			SoulMesh.GiveAll(path.Haze)
			SoulMesh.GiveAll(path.Wisps)
			SoulMesh.GiveAll(path.Cracks)
			SoulMesh.GiveAll(path.Bursts)
			SoulVfxKit.GiveBlocks(path.Rocks)
			paths[index] = paths[#paths]
			paths[#paths] = nil
		else
			n = renderPath(path, now, parts, cframes, n, park)
		end
	end
	for index = #marks, 1, -1 do
		if now - marks[index].Start >= DRAW + FADE + 2 * STAGGER then
			freeMark(index)
		else
			n = renderMark(marks[index], now, parts, cframes, n, park)
		end
	end
	for index = #tornadoes, 1, -1 do
		if now - tornadoes[index].Last >= HOLD + CLOSE then
			freeTornado(index)
		else
			n = renderTornado(tornadoes[index], now, parts, cframes, n, park)
		end
	end
	return n
end

function PirateHunterVFX.Init(parent: Instance, park: CFrame)
	SoulVfxKit.FillProps(blades, "HunterBlade", 3 * CASTERS, parent, park)
	SoulVfxKit.FillProps(ghosts, "HunterGhost", TORNADOES * SWORDS, parent, park)
	SoulMesh.Reserve("Crescent", 2 * #SLASHES * CASTERS)
	SoulMesh.Reserve("Edge", #SLASHES * CASTERS)
	SoulMesh.Reserve(
		"Slit",
		PATHS * (3 * #LINES + 2 * PATH_WISPS + CRACKS + START_CRACKS)
			+ TORNADOES * GROUND_CRACKS
			+ MARKS * 6
			+ CASTERS * 2 * AURA_WISPS
	)
	SoulMesh.Reserve("Fire", PATHS * (2 * HAZE_MAX + 2 * BURSTS) + CASTERS * (AURA + 3) + MARKS)
	SoulMesh.Reserve("Funnel", TORNADOES)
	SoulMesh.Reserve("Coil", TORNADOES * RINGS)
	SoulMesh.Reserve("CoilRim", TORNADOES * RINGS)
	SoulMesh.Reserve("Sweep", TORNADOES * SWEEPS)
	SoulMesh.Reserve("SweepRim", TORNADOES * SWEEPS)
	SoulMesh.Reserve("Puff", TORNADOES * PUFFS)
	SoulMesh.Reserve("Puddle", TORNADOES * 2)
	SoulMesh.Reserve("Swirl", TORNADOES * SWIRLS + CASTERS * PULLS)
	RunService.PreSimulation:Connect(applyPoses)
end

return PirateHunterVFX
