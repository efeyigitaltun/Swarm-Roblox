--!strict
-- Flame Pillar'ın Q ve ulti görselleri (sadece istemci, hasar yok):
--   * Slash ("FlameSlash", Q'da bir kez, oyuncuya bağlı; Direction = yol, Radius = yolun boyu): elinde alevli kılıç
--     (assets/SoulWeapons/FlameSword) belirir, arkasında alevle atılır, varırken alev hilali çizer; yol tutuşur.
--   * Trail ("FlameDash", iz yandıkça 0.3 sn'de bir, yol boyunca halkalar): izi yanar tutar.
--   * Breath ("FlameCharge", ulti boyunca 0.3 sn'de bir, oyuncuya bağlı; Radius = alanın boyu): alevden bir ejderha
--     (Util/FlamePillarShapes) oyuncuya dolanır, başı önde durur ve kılıcın her savruluşuyla birlikte saldırır; ağzından
--     alev çıkar, önündeki yer yanar. Ejderha oyuncunun baktığı yöne döner.
-- Hareket Util/FlamePillarPose'da. Alev demetleri Util/SoulMesh havuzundan, parçacıklar açılışta kurulan yayıcılardan gelir.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local FlamePillarPose = require(script.Parent.FlamePillarPose)
local ModelTemplate = require(script.Parent.ModelTemplate)
local SkillPose = require(script.Parent.SkillPose)
local SoulMesh = require(script.Parent.SoulMesh)
local SoulVfxKit = require(script.Parent.SoulVfxKit)

type Tongue = { Shot: SoulMesh.Shot, At: Vector3, Tall: number, Wide: number, Period: number, Phase: number }
type Fan = { Anchor: BasePart, Emitters: { ParticleEmitter } } -- havuzdaki yayıcı kutusu
type Lick = { Shot: SoulMesh.Shot, At: number, Side: number, Phase: number, Period: number } -- At: baştan uzaklık (stud)
type Breath = {
	Start: number,
	Last: number, -- son yenilenme
	Tick: number, -- son kare
	Range: number,
	Yaw: number, -- ejderhanın yönü; oyuncunun yönünü yumuşakça izler
	Head: { SoulMesh.Shot },
	Jaw: { SoulMesh.Shot },
	Body: { SoulMesh.Shot },
	Ridge: { SoulMesh.Shot },
	Mane: { SoulMesh.Shot },
	Licks: { Lick }, -- gövdeden kalkan alevler
	Arcs: { SoulMesh.Shot }, -- kılıcın savurduğu hilal
	Glow: SoulMesh.Shot?,
	Muzzle: Fan?, -- ejderhanın ağzı
	Field: Fan?, -- yanan zemin
	Lit: boolean,
	Cut: number, -- son savruluş (sarsıntı bir kez)
}
type Pose = { Time: number, X: number, Y: number, Z: number, Jaw: number } -- başın oyuncuya göre yeri, ağız açıklığı (0-1)
type Slash = {
	Start: number,
	Yaw: number,
	Arcs: { SoulMesh.Shot },
	Comet: { SoulMesh.Shot },
	Burst: { SoulMesh.Shot },
	Ring: SoulMesh.Shot?,
	Landed: boolean,
}
type Cast = {
	UserId: number,
	Character: Model,
	Root: BasePart,
	Joints: SkillPose.Joints,
	Lower: number, -- bacakların poz ağırlığı (yürürken 0)
	Sword: SoulVfxKit.Prop?,
	Hand: BasePart?,
	Grip: CFrame,
	Slash: Slash?,
	Breath: Breath?,
}
type Trail = {
	From: Vector3,
	To: Vector3,
	Yaw: number,
	Start: number,
	Last: number,
	Tongues: { Tongue },
	Soot: SoulMesh.Shot?,
	Glow: SoulMesh.Shot?,
	Field: Fan?,
	Lit: boolean,
}

local RED, ORANGE, YELLOW = Color3.fromRGB(206, 44, 10), Color3.fromRGB(255, 112, 16), Color3.fromRGB(255, 208, 84)
local EMBER, SCORCH, SOOT = Color3.fromRGB(190, 58, 12), Color3.fromRGB(110, 28, 8), Color3.fromRGB(34, 20, 16)
local WHITE, SCALE = Color3.fromRGB(255, 246, 214), Color3.fromRGB(148, 30, 12) -- en sıcak yer, ejderhanın pulu
local UP = Vector3.yAxis

local CASTERS, BREATHS, TRAILS = 4, 3, 3 -- aynı anda kılıçla, ultide, yanan izle çizilen
local GRIP = CFrame.Angles(math.rad(-140), 0, 0) -- kaynak/fp.py'deki TILT ile aynı (sol el buna göre uzanır)
local R6_HAND = CFrame.new(0, -1.02, 0)
local DASH_TIME = 0.17 -- sn
local COMET, COMET_TIME = 3, 0.3 -- atılırken arkadaki alev: demet, sn
local ARC_RADIUS, ARC_TIME = 7.4, 0.3 -- kesik: stud, sn
local BURST, BURST_TIME = 6, 0.4 -- kesiğin vurduğu yerden fışkıran alev
local SITE_GAP, MAX_SITES, SITE_SIDE = 2.7, 15, 1.7 -- izdeki alevlerin arası (stud), en çok kaç yerde, yana kayması
local TRAIL_WIDTH = 8 -- stud
-- Ejderha: gövde halkası, aralığı (stud), baştan sonra oyuncuya dolanan kısım (tur, yarıçap, yükseklik).
local SEGMENTS, SPACING = 34, 1.22
local COIL_FROM, COIL_TURNS, COIL_NEAR, COIL_FAR = math.rad(-25), 1.2, 3.7, 5.2
local COIL_TOP, COIL_LOW = 4.3, 0.9
local NECK_STEPS, COIL_STEPS = 12, 36 -- omurga eğrisinin örnekleri
local MANE, LICKS = 5, 12
local ARRIVE = 0.7 -- sn; ejderha oyuncunun çevresinden dönerek öne çıkar
local TURN_SPEED = 9 -- 1/sn; ejderhanın oyuncunun yönünü izlemesi
local HINGE = Vector3.new(0, -0.1, -1.3) -- çenenin kafadaki menteşesi (kaynak/ejderha.py)
-- Başın savrulması; anlar kılıcınkiyle aynıdır (FlamePillarPose.Cuts: sola, sağa, aşağı).
local LUNGES: { Pose } = {
	{ Time = 0, X = 2.6, Y = 4.6, Z = -4.6, Jaw = 0.35 },
	{ Time = 0.24, X = -3.6, Y = 2.7, Z = -6.6, Jaw = 1 },
	{ Time = 0.55, X = -3.4, Y = 3.2, Z = -6, Jaw = 0.55 },
	{ Time = 0.82, X = -2.8, Y = 4.6, Z = -4.6, Jaw = 0.35 },
	{ Time = 1.04, X = 3.6, Y = 2.7, Z = -6.6, Jaw = 1 },
	{ Time = 1.35, X = 3.2, Y = 3.4, Z = -5.8, Jaw = 0.55 },
	{ Time = 1.64, X = 0.4, Y = 6.4, Z = -3.8, Jaw = 0.25 },
	{ Time = 1.86, X = 0, Y = 2.4, Z = -8.6, Jaw = 1.1 },
	{ Time = 2.12, X = 0.2, Y = 2.7, Z = -7.8, Jaw = 0.5 },
	{ Time = 2.4, X = 2.6, Y = 4.6, Z = -4.6, Jaw = 0.35 },
}
-- sn; yenilenmeyen alev HOLD kadar tam yanar, FADE_TIME'da söner. Sunucu 0.3 sn'de bir yeniler: HOLD ondan büyük kalmalı.
local HOLD, FADE_TIME = 0.55, 0.3
local SHAKE_CUT, SHAKE_BREATH, SHAKE_LUNGE, SHAKE_RANGE = 0.4, 0.4, 0.12, 55
local WALKING, LEG_BLEND = 1.5, 12 -- stud/sn, 1/sn

local FlamePillarVFX = {}

local swords: { SoulVfxKit.Prop } = {}
local muzzles: { Fan } = {}
local fields: { Fan } = {}
local casts: { Cast } = {}
local trails: { Trail } = {}
local clock = 0
local width = 12 -- stud; ulti alevinin genişliği (Config)
-- Omurga eğrisi: baştan kuyruğa noktalar ve baştan uzaklıkları. Her karede yeniden yazılır.
local spine: { Vector3 } = table.create(NECK_STEPS + COIL_STEPS + 1, Vector3.zero)
local spans: { number } = table.create(NECK_STEPS + COIL_STEPS + 1, 0)
local pose: { [string]: CFrame } = {}
local under: { [string]: CFrame } = {}
local random = Random.new()
local ease = SoulVfxKit.EaseOut
local place = SoulMesh.Place

local function burn(fan: Fan?, on: boolean)
	if fan then
		for _, emitter in fan.Emitters do
			if emitter.Enabled ~= on then
				emitter.Enabled = on
			end
		end
	end
end

local function giveFan(pool: { Fan }, fan: Fan?)
	if fan then
		burn(fan, false)
		table.insert(pool, fan)
	end
end

-- Yenilenen alevin parlaklığı: HOLD boyunca 1, sonra söner.
local function fadeOf(last: number, now: number): number
	return 1 - math.clamp((now - last - HOLD) / FADE_TIME, 0, 1)
end

local function takeShots(list: { SoulMesh.Shot }, kind: SoulMesh.Kind, count: number)
	for k = 1, count do
		local shot = SoulMesh.Take(kind, ({ RED, ORANGE, YELLOW })[k], true)
		if shot then
			table.insert(list, shot)
		end
	end
end

-- Alev hilali: dilli iki katman, içinde sarı ve beyaz öz.
local function takeArcs(list: { SoulMesh.Shot })
	for k, color in { RED, ORANGE, YELLOW, WHITE } do
		local shot = SoulMesh.Take(if k <= 2 then "FlameArc" else "Crescent", color, true)
		if shot then
			table.insert(list, shot)
		end
	end
end

-- plane: savruluşun düzlemi (sağdan sola, -X'e doğru), since: başından beri geçen süre.
local function renderArcs(
	arcs: { SoulMesh.Shot },
	plane: CFrame,
	since: number,
	size: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local sweep, gone = ease(since / 0.1, 2), math.clamp((since - 0.07) / (ARC_TIME - 0.07), 0, 1)
	local shown = since > 0 and gone < 1
	local wide = size * (0.7 + 0.3 * sweep + 0.14 * gone)
	for k, shot in arcs do
		n += 1
		parts[n] = shot.Part
		if not shown then
			cframes[n] = park
			continue
		end
		-- Öz önce söner, dış alev en son; hepsi savruluş yönünde biraz ayrı durur.
		local radius = wide * (1.1 - 0.085 * k)
		shot.Part.Transparency = math.clamp(gone * (0.9 + 0.35 * k) - 0.1, 0, 1)
		cframes[n] = place(
			shot,
			plane * CFrame.Angles(0, math.rad(-70 + 95 * sweep) - 0.07 * k, 0) * CFrame.new(0, 0.05 * k, 0),
			Vector3.new(radius, radius * 1.3, radius * (1 - 0.03 * k))
		)
	end
	return n
end

-- Oyuncu --------------------------------------------------------------------------------------------
local function endSlash(cast: Cast)
	local slash = cast.Slash
	if slash then
		SoulMesh.GiveAll(slash.Arcs)
		SoulMesh.GiveAll(slash.Comet)
		SoulMesh.GiveAll(slash.Burst)
		SoulMesh.Give(slash.Ring)
		cast.Slash = nil
	end
end

local function endBreath(cast: Cast)
	local breath = cast.Breath
	if breath then
		for _, list in { breath.Head, breath.Jaw, breath.Body, breath.Ridge, breath.Mane, breath.Arcs } do
			SoulMesh.GiveAll(list)
		end
		for _, lick in breath.Licks do
			SoulMesh.Give(lick.Shot)
		end
		SoulMesh.Give(breath.Glow)
		giveFan(muzzles, breath.Muzzle)
		giveFan(fields, breath.Field)
		cast.Breath = nil
	end
end

local function finish(index: number)
	local cast = casts[index]
	endSlash(cast)
	endBreath(cast)
	SkillPose.Restore(cast.Joints)
	if cast.Sword then
		SoulVfxKit.GiveProp(swords, cast.Sword)
	end
	table.remove(casts, index)
end

-- Oyuncunun süren kaydı; yoksa kılıcıyla yenisi.
local function castOf(userId: number, root: BasePart): Cast?
	for index, cast in casts do
		if cast.UserId == userId then
			if cast.Root == root then
				return cast
			end
			finish(index)
			break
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
		Sword = nil,
		Hand = nil,
		Grip = GRIP,
		Slash = nil,
		Breath = nil,
	}
	local hand, arm = character:FindFirstChild("RightHand"), character:FindFirstChild("Right Arm")
	if hand and hand:IsA("BasePart") then
		cast.Hand = hand
		cast.Sword = SoulVfxKit.TakeProp(swords, math.clamp(root.Size.Y / 2, 0.7, 1.5))
	elseif arm and arm:IsA("BasePart") then
		cast.Hand, cast.Grip = arm, R6_HAND * GRIP
		cast.Sword = SoulVfxKit.TakeProp(swords, 1)
	end
	table.insert(casts, cast)
	return cast
end

-- Yanan iz ------------------------------------------------------------------------------------------
local function light(now: number, from: Vector3, yaw: number, distance: number)
	if #trails >= TRAILS or distance < 1 then
		return
	end
	local turn = CFrame.Angles(0, yaw, 0)
	local trail: Trail = {
		From = from,
		To = from + turn.LookVector * distance,
		Yaw = yaw,
		Start = now,
		Last = now,
		Tongues = {},
		Soot = SoulMesh.Take("Puddle", SOOT, false),
		Glow = SoulMesh.Take("Puddle", EMBER, true),
		Field = table.remove(fields),
		Lit = false,
	}
	local sites = math.clamp(math.round(distance / SITE_GAP), 1, MAX_SITES)
	for site = 1, sites do
		local side = (if site % 2 == 0 then SITE_SIDE else -SITE_SIDE) * random:NextNumber(0.5, 1.1)
		local at = Vector3.new(side, 0, -distance * (site - 0.5) / sites)
		local tall, period = random:NextNumber(4.2, 5.8), random:NextNumber(0.55, 0.8)
		-- Dışta turuncu, içte sarı demet, iki yerde bir arkada büyük kızıl; nöbetleşe yükselirler.
		for k = 1, if site % 2 == 0 then 3 else 2 do
			local outer = k == 1
			local color = ({ ORANGE, YELLOW, RED })[k]
			local shot = SoulMesh.Take("Fire", color, true)
			if shot then
				table.insert(trail.Tongues, {
					Shot = shot,
					At = at + Vector3.new(0, 0, if outer then 0 else SITE_GAP / 2),
					Tall = tall * ({ 1, 0.62, 1.3 })[k],
					Wide = ({ 4.6, 3, 5.6 })[k],
					Period = period,
					Phase = (site * 0.37 + k * 0.45) % 1,
				})
			end
		end
	end
	table.insert(trails, trail)
end

-- İzin üstündeki bir nokta: iz yanmayı sürdürür.
function FlamePillarVFX.Trail(now: number, ground: Vector3)
	for _, trail in trails do
		local path = trail.To - trail.From
		local toward = Vector3.new(ground.X - trail.From.X, 0, ground.Z - trail.From.Z)
		local share = math.clamp(toward:Dot(path) / math.max(path:Dot(path), 0.01), 0, 1)
		if (toward - path * share).Magnitude < 1.5 then
			trail.Last = now
			return
		end
	end
end

local function freeTrail(index: number)
	local trail = trails[index]
	for _, tongue in trail.Tongues do
		SoulMesh.Give(tongue.Shot)
	end
	SoulMesh.Give(trail.Soot)
	SoulMesh.Give(trail.Glow)
	giveFan(fields, trail.Field)
	trails[index] = trails[#trails]
	trails[#trails] = nil
end

local function renderTrail(
	trail: Trail,
	now: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local age = now - trail.Start
	local fade = fadeOf(trail.Last, now)
	local path = trail.To - trail.From
	local distance = path.Magnitude
	local base = CFrame.new(trail.From) * CFrame.Angles(0, trail.Yaw, 0)
	local field = trail.Field
	if field and not trail.Lit and age >= DASH_TIME * 0.6 then
		trail.Lit = true
		field.Anchor.CFrame = base * CFrame.new(0, 0.4, -distance / 2)
		field.Anchor.Size = Vector3.new(TRAIL_WIDTH * 0.8, 0.6, distance)
	end
	burn(field, trail.Lit and now - trail.Last <= HOLD)
	for _, tongue in trail.Tongues do
		n += 1
		parts[n] = tongue.Shot.Part
		-- Alev oyuncunun geçtiği yerden başlayarak tutuşur.
		local since = age + DASH_TIME * tongue.At.Z / distance
		local power = ease(since / 0.18, 2.5) * fade
		if since <= 0 or power <= 0.04 then
			cframes[n] = park
			continue
		end
		-- Demet yerden yükselir, boyu değişmeden yukarı akar ve saydamlaşıp kaybolur; yeniden doğarken başka yöne bakar.
		local cycle = age / tongue.Period + tongue.Phase
		local life = cycle % 1
		local tall, wide = tongue.Tall * power, tongue.Wide * (0.3 + 0.7 * power)
		local lift = tall * (0.4 * life - 0.7 * (1 - math.min(life / 0.35, 1)) ^ 2) - 0.2
		tongue.Shot.Part.Transparency = 0.05 + 0.95 * math.clamp((life - 0.5) / 0.5, 0, 1)
		cframes[n] = place(
			tongue.Shot,
			base
				* CFrame.new(tongue.At + UP * lift)
				* CFrame.Angles(0, math.floor(cycle) * 2.4 + tongue.Phase * 6.28 + life * 0.4, 0),
			Vector3.new(wide, tall, wide)
		)
	end
	-- Yerdeki yanık ve kor: yol açıldıkça uzar.
	local open = math.clamp(age / DASH_TIME, 0.05, 1)
	for k = 1, 2 do
		local shot = if k == 1 then trail.Soot else trail.Glow
		if shot then
			n += 1
			parts[n] = shot.Part
			if fade <= 0.04 then
				cframes[n] = park
				continue
			end
			local wide = if k == 1 then TRAIL_WIDTH * 1.15 else TRAIL_WIDTH * 0.8
			shot.Part.Transparency = 1 - (if k == 1 then 0.75 else 0.6) * fade
			cframes[n] = place(
				shot,
				base * CFrame.new(0, if k == 1 then 0.02 else 0.05, -distance * open / 2),
				Vector3.new(wide, 1.2, distance * open * (if k == 1 then 1.2 else 1.05))
			)
		end
	end
	return n
end

-- Q -------------------------------------------------------------------------------------------------
-- yaw: yolun yönü, distance: boyu, groundY: yerin yüksekliği.
function FlamePillarVFX.Slash(
	now: number,
	userId: number,
	root: BasePart,
	yaw: number,
	distance: number,
	groundY: number
)
	local from = Vector3.new(root.Position.X, groundY, root.Position.Z)
	light(now, from, yaw, distance)
	SoulVfxKit.Dust(from, 8)
	SoulVfxKit.Embers(from + UP * 2, 10)
	local cast = castOf(userId, root)
	if cast then
		endSlash(cast)
		local slash: Slash = {
			Start = now,
			Yaw = yaw,
			Arcs = {},
			Comet = {},
			Burst = {},
			Ring = SoulMesh.Take("Ring", ORANGE, true),
			Landed = false,
		}
		takeArcs(slash.Arcs)
		takeShots(slash.Comet, "Fire", COMET)
		for k = 1, BURST do
			local shot = SoulMesh.Take("Fire", if k % 2 == 0 then YELLOW else ORANGE, true)
			if shot then
				table.insert(slash.Burst, shot)
			end
		end
		cast.Slash = slash
	end
end

local function renderSlash(
	cast: Cast,
	slash: Slash,
	now: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local time = now - slash.Start
	local here = cast.Root.Position
	local frame = CFrame.new(here) * CFrame.Angles(0, slash.Yaw, 0)
	-- Atılırken gövdeyi saran, arkaya uzanan alev.
	local trailing = math.clamp(time / 0.05, 0, 1)
		* (1 - math.clamp((time - DASH_TIME) / (COMET_TIME - DASH_TIME), 0, 1))
	for k, shot in slash.Comet do
		n += 1
		parts[n] = shot.Part
		if trailing <= 0.04 then
			cframes[n] = park
			continue
		end
		local slim = 1.15 - 0.27 * k
		shot.Part.Transparency = 1 - 0.85 * trailing
		cframes[n] = place(
			shot,
			frame
				* CFrame.new(0, -0.4, -0.6 + 0.3 * k)
				* CFrame.Angles(math.rad(84), 0, 0)
				* CFrame.Angles(0, k * 2 + time * 16, 0),
			Vector3.new(5 * slim, 11 * slim * trailing, 5 * slim)
		)
	end
	-- Kesik: alev hilali sağ üstten sola iner.
	local since = time - FlamePillarPose.SkillCut
	local front = frame * CFrame.new(0, 0, -4)
	if since >= 0.05 and not slash.Landed then
		slash.Landed = true
		SoulVfxKit.Shake(front.Position, SHAKE_CUT, SHAKE_RANGE)
		SoulVfxKit.Embers(front.Position, 34)
		SoulVfxKit.Dust(front.Position - UP * 2.4, 8)
		SoulVfxKit.Light(front.Position, 8)
		SoulVfxKit.Flash(now, front.Position, 1.8)
	end
	n = renderArcs(
		slash.Arcs,
		frame * CFrame.new(0, 0.2, 0) * CFrame.Angles(0, 0, math.rad(32)),
		since,
		ARC_RADIUS,
		parts,
		cframes,
		n,
		park
	)
	-- Vurduğu yerden yelpaze gibi fışkıran alev ve yerde açılan halka.
	local share = (since - 0.05) / BURST_TIME
	local shown = share > 0 and share < 1
	local ground = front * CFrame.new(0, -2.8, -1)
	for k, shot in slash.Burst do
		n += 1
		parts[n] = shot.Part
		if not shown then
			cframes[n] = park
			continue
		end
		local side = (k - 0.5) / BURST * 2 - 1
		local tall = (6.5 - 2 * math.abs(side)) * ease(share / 0.35, 2)
		shot.Part.Transparency = math.clamp((share - 0.35) / 0.65, 0, 1)
		cframes[n] = place(
			shot,
			ground
				* CFrame.Angles(0, -side * 1.1, 0)
				* CFrame.new(0, 2 * share * share, -1.5 - 3.5 * ease(share, 2))
				* CFrame.Angles(math.rad(-38), 0, 0)
				* CFrame.Angles(0, k * 2.1, 0),
			Vector3.new(3.6, tall, 3.6)
		)
	end
	if slash.Ring then
		n += 1
		parts[n] = slash.Ring.Part
		if shown then
			local wide = 4 + 13 * ease(share, 3)
			slash.Ring.Part.Transparency = share
			cframes[n] = place(slash.Ring, ground * CFrame.new(0, 0.1, 0), Vector3.new(wide, 6, wide))
		else
			cframes[n] = park
		end
	end
	return n
end

-- Ulti ----------------------------------------------------------------------------------------------
local function takeInto(list: { SoulMesh.Shot }, kind: SoulMesh.Kind, color: Color3, neon: boolean, count: number)
	for _ = 1, count do
		local shot = SoulMesh.Take(kind, color, neon)
		if shot then
			table.insert(list, shot)
		end
	end
end

-- range: alanın boyu. Sürerken yeniden çağrılınca ejderha kalır.
function FlamePillarVFX.Breath(now: number, userId: number, root: BasePart, range: number)
	local cast = castOf(userId, root)
	if cast == nil then
		return
	end
	local old = cast.Breath
	if old then
		old.Last = now
		return
	end
	local look = root.CFrame.LookVector
	local breath: Breath = {
		Start = now,
		Last = now,
		Tick = now,
		Range = range,
		Yaw = math.atan2(-look.X, -look.Z),
		Head = {},
		Jaw = {},
		Body = {},
		Ridge = {},
		Mane = {},
		Licks = {},
		Arcs = {},
		Glow = SoulMesh.Take("Puddle", SCORCH, true),
		Muzzle = table.remove(muzzles),
		Field = table.remove(fields),
		Lit = false,
		Cut = 0,
	}
	-- Pullar gölgelidir, boynuz, yele, dişler ve pul araları kor gibi parlar.
	takeInto(breath.Head, "DragonHead", SCALE, false, 1)
	takeInto(breath.Head, "DragonBright", ORANGE, true, 1)
	takeInto(breath.Head, "DragonGlow", YELLOW, true, 1)
	takeInto(breath.Jaw, "DragonJaw", SCALE, false, 1)
	takeInto(breath.Jaw, "DragonJawGlow", YELLOW, true, 1)
	takeInto(breath.Body, "DragonBody", SCALE, false, SEGMENTS)
	takeInto(breath.Ridge, "DragonRidge", ORANGE, true, SEGMENTS)
	for k = 1, MANE do
		takeInto(breath.Mane, "Fire", if k % 2 == 0 then YELLOW else ORANGE, true, 1)
	end
	for k = 1, LICKS do
		local shot = SoulMesh.Take("Fire", ({ ORANGE, YELLOW, RED })[k % 3 + 1], true)
		if shot then
			table.insert(breath.Licks, {
				Shot = shot,
				At = k * SEGMENTS * SPACING * 0.9 / LICKS,
				Side = if k % 2 == 0 then 0.5 else -0.5,
				Phase = k * 0.382 % 1,
				Period = random:NextNumber(0.5, 0.7),
			})
		end
	end
	takeArcs(breath.Arcs)
	cast.Breath = breath
end

-- Başın döngüdeki yeri ve ağız açıklığı.
local function lungeAt(time: number): (Vector3, number)
	local k = 1
	while k < #LUNGES - 1 and time > LUNGES[k + 1].Time do
		k += 1
	end
	local a, b = LUNGES[k], LUNGES[k + 1]
	local share = math.clamp((time - a.Time) / (b.Time - a.Time), 0, 1)
	share = share * share * (3 - 2 * share)
	return Vector3.new(a.X, a.Y, a.Z):Lerp(Vector3.new(b.X, b.Y, b.Z), share), a.Jaw + (b.Jaw - a.Jaw) * share
end

-- Omurgayı oyuncunun eksenlerinde kurar: head'den arkaya iner, oyuncunun sağından geçip çevresine dolanır. Boyunu döner.
local function layPath(head: CFrame, age: number, scale: number): number
	local start = head.Position
	local entry = Vector3.new(math.cos(COIL_FROM) * COIL_NEAR, COIL_TOP, math.sin(COIL_FROM) * COIL_NEAR) * scale
	local reach = (entry - start).Magnitude * 0.5
	local a, b =
		start - head.LookVector * reach, entry - Vector3.new(-math.sin(COIL_FROM), 0.1, math.cos(COIL_FROM)) * reach
	local long = 0
	for k = 1, NECK_STEPS + COIL_STEPS + 1 do
		local point: Vector3
		if k <= NECK_STEPS then
			local s = (k - 1) / NECK_STEPS
			local r = 1 - s
			point = start * r ^ 3 + a * (3 * r * r * s) + b * (3 * r * s * s) + entry * s ^ 3
		else
			local s = (k - 1 - NECK_STEPS) / COIL_STEPS
			local turn = COIL_FROM + s * COIL_TURNS * 2 * math.pi
			-- Gövde boyunca kuyruğa akan dalga; dolanmanın başında sıfırdır.
			local calm = math.min(s * 5, 1)
			local out = COIL_NEAR + (COIL_FAR - COIL_NEAR) * s + 0.45 * calm * math.sin(s * 15 - age * 6)
			local high = COIL_TOP + (COIL_LOW - COIL_TOP) * s ^ 0.8 + 0.4 * calm * math.sin(s * 17 - age * 5)
			point = Vector3.new(math.cos(turn) * out, high, math.sin(turn) * out) * scale
		end
		if k > 1 then
			long += (point - spine[k - 1]).Magnitude
		end
		spine[k], spans[k] = point, long
	end
	return long
end

-- Omurganın baştan distance uzaktaki noktası, başa doğru yönü ve bulunduğu örnek. hint: aramanın başladığı örnek.
local function spineAt(distance: number, hint: number): (Vector3, Vector3, number)
	local k = hint
	while k < #spine - 1 and distance > spans[k + 1] do
		k += 1
	end
	local share = (distance - spans[k]) / math.max(spans[k + 1] - spans[k], 0.01)
	-- Yön örnekler arasında yumuşar; halkalar basamak yapmaz.
	local near = spine[math.max(k - 1, 1)] - spine[k + 1]
	local far = spine[k] - spine[math.min(k + 2, #spine)]
	return spine[k]:Lerp(spine[k + 1], share), near.Unit:Lerp(far.Unit, share), k
end

local function parkShots(
	list: { SoulMesh.Shot },
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	for _, shot in list do
		n += 1
		parts[n], cframes[n] = shot.Part, park
	end
	return n
end

local function renderBreath(
	cast: Cast,
	breath: Breath,
	now: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local age = now - breath.Start
	local fade = fadeOf(breath.Last, now)
	local root = cast.Root
	local look = root.CFrame.LookVector
	local behind = math.atan2(-look.X, -look.Z) - breath.Yaw
	behind = math.atan2(math.sin(behind), math.cos(behind))
	breath.Yaw += behind * (1 - math.exp(-TURN_SPEED * (now - breath.Tick)))
	breath.Tick = now
	local high = 3 * SkillPose.HeightScale(cast.Character, root)
	local base = CFrame.new(root.Position - UP * high) * CFrame.Angles(0, breath.Yaw, 0)
	local scale = breath.Range / 15
	local arrive = ease((age - 0.06) / ARRIVE, 2)
	local burning = arrive > 0.6 and now - breath.Last <= HOLD

	-- Baş: kılıçla aynı anda savrulur, hızlanınca yatar, gittiği yana bakar.
	local time = math.max(age - FlamePillarPose.Aimed, 0) % FlamePillarPose.Loop
	local spot, jaw = lungeAt(time)
	local before = lungeAt(math.max(time - 0.05, 0))
	local rush = math.clamp((spot.X - before.X) / 1.5, -1, 1)
	local head = CFrame.new(spot * scale)
		* CFrame.Angles(0, math.rad(-6 * spot.X) - 0.35 * rush, 0)
		* CFrame.Angles(math.rad(-5 * (spot.Y - 2.6)) + 0.05 * math.sin(age * 5), 0, 0)
		* CFrame.Angles(0, 0, -0.4 * rush + 0.06 * math.sin(age * 3.4))
	local long = layPath(head, age, scale)
	-- Gelirken baş omurgayı kuyruktan öne doğru izler, gövde arkasından çıkar.
	local late = (1 - arrive) * long
	if late > 0.05 then
		local at, toward = spineAt(late, 1)
		head = CFrame.lookAt(at, at + toward):Lerp(head, math.clamp(1 - late / 4, 0, 1))
		jaw = 0.8
	end

	local mouth = base * head * CFrame.new(Vector3.new(0, 0, -5) * scale)
	if burning and not breath.Lit then
		breath.Lit = true
		SoulVfxKit.Shake(mouth.Position, SHAKE_BREATH, SHAKE_RANGE)
		SoulVfxKit.Light(mouth.Position, 7)
		SoulVfxKit.Embers(mouth.Position, 30)
		if breath.Field then
			breath.Field.Anchor.Size = Vector3.new(width * 0.85, 0.6, breath.Range * 0.75)
		end
	end
	if breath.Muzzle then
		breath.Muzzle.Anchor.CFrame = mouth
	end
	if breath.Field then
		breath.Field.Anchor.CFrame = base * CFrame.new(0, 0.4, -breath.Range * 0.6)
	end
	burn(breath.Muzzle, burning)
	burn(breath.Field, burning)

	-- Kılıcın savurduğu alev hilali.
	local cut, since = 0, -1
	if age > FlamePillarPose.Aimed and fade > 0.5 then
		for k, moment in FlamePillarPose.Cuts do
			if time >= moment and time < moment + ARC_TIME then
				cut, since = k, time - moment
			end
		end
	end
	if cut ~= 0 and cut ~= breath.Cut and since > 0.08 then
		SoulVfxKit.Shake(mouth.Position, if cut == 3 then SHAKE_LUNGE * 2.5 else SHAKE_LUNGE, SHAKE_RANGE)
		SoulVfxKit.Embers(mouth.Position, if cut == 3 then 24 else 12)
		breath.Cut = cut
	end
	-- Sağdan sola, ters çevrilince soldan sağa, dik çevrilince yukarıdan aşağı.
	local tilt = ({ math.rad(24), math.rad(180 - 24), math.rad(80) })[cut] or 0
	n = renderArcs(
		breath.Arcs,
		base * CFrame.new(0, high + 0.3, 0) * CFrame.Angles(0, 0, tilt),
		since,
		5.6 * scale,
		parts,
		cframes,
		n,
		park
	)

	if fade <= 0.04 or arrive <= 0 then
		for _, list in { breath.Head, breath.Jaw, breath.Body, breath.Ridge, breath.Mane } do
			n = parkShots(list, parts, cframes, n, park)
		end
		for _, lick in breath.Licks do
			n += 1
			parts[n], cframes[n] = lick.Shot.Part, park
		end
		if breath.Glow then
			n += 1
			parts[n], cframes[n] = breath.Glow.Part, park
		end
		return n
	end

	-- Biterken incelip saydamlaşır.
	local solid = scale * (0.35 + 0.65 * fade)
	local clear = 1 - fade
	for _, shot in breath.Head do
		n += 1
		parts[n] = shot.Part
		shot.Part.Transparency = clear
		cframes[n] = place(shot, base * head, Vector3.one * solid)
	end
	local hinge = head * CFrame.new(HINGE * solid) * CFrame.Angles(math.rad(-4 - 30 * jaw), 0, 0)
	for _, shot in breath.Jaw do
		n += 1
		parts[n] = shot.Part
		shot.Part.Transparency = clear
		cframes[n] = place(shot, base * hinge, Vector3.one * solid)
	end
	-- Yele: başın arkasından geriye akan alev.
	for k, shot in breath.Mane do
		n += 1
		parts[n] = shot.Part
		local around = (k - 1) / (MANE - 1) * 2 - 1
		shot.Part.Transparency = 0.15 + 0.85 * clear
		cframes[n] = place(
			shot,
			base
				* head
				* CFrame.new(Vector3.new(around * 0.9, 1.3 - 0.8 * around * around, 0.2) * solid)
				* CFrame.Angles(0, around * 0.35, 0)
				* CFrame.Angles(math.rad(68) + 0.08 * math.sin(age * 9 + k), 0, 0)
				* CFrame.Angles(0, k * 2.4 + 0.35 * math.sin(age * 7 + k * 2), 0),
			Vector3.new(2.6, 5.2 + 0.4 * math.sin(age * 11 + k * 1.7), 2.6) * solid
		)
	end
	-- Gövde: halkalar omurgada dizilir, kuyruğa doğru incelir.
	local step = math.min(SPACING * scale, long / SEGMENTS)
	local hint = 1
	for k = 1, SEGMENTS do
		local distance = late + (k - 0.45) * step
		local body, ridge = breath.Body[k], breath.Ridge[k]
		local at, toward, found = spineAt(math.min(distance, long), hint)
		hint = found
		local share = k / SEGMENTS
		-- Boyun kafaya uyar, ortası dolgun, son üçte biri sivrilir.
		local thick = (1 + 0.12 * math.sin(math.pi * math.min(share * 1.6, 1)))
			* math.min((1.02 - share) / 0.42, 1) ^ 0.8
		local shown = distance < long
		local frame = if shown then base * CFrame.lookAt(at, at + toward) else park
		local size = Vector3.new(thick * solid, thick * solid, step)
		if body then
			n += 1
			parts[n] = body.Part
			body.Part.Transparency = clear
			cframes[n] = if shown then place(body, frame, size) else park
		end
		if ridge then
			n += 1
			parts[n] = ridge.Part
			ridge.Part.Transparency = clear
			cframes[n] = if shown then place(ridge, frame, size) else park
		end
	end
	-- Gövdeden kalkıp kuyruğa doğru yatan alevler.
	for _, lick in breath.Licks do
		n += 1
		parts[n] = lick.Shot.Part
		local cycle = age / lick.Period + lick.Phase
		local life = cycle % 1
		local distance = late + (lick.At + 1.6 * life) * scale
		if distance >= long - 1 then
			cframes[n] = park
			continue
		end
		local at, toward = spineAt(distance, 1)
		local thin = 1 - 0.6 * distance / long
		lick.Shot.Part.Transparency = 1 - (1 - math.clamp((life - 0.5) / 0.5, 0, 1)) * 0.9 * fade
		cframes[n] = place(
			lick.Shot,
			base
				* CFrame.lookAt(at, at + toward)
				* CFrame.new(lick.Side * thin, (0.1 + 1.1 * life) * thin, 0)
				* CFrame.Angles(math.rad(48), 0, 0)
				* CFrame.Angles(0, math.floor(cycle) * 2.4 + lick.Phase * 6.28, 0),
			Vector3.new(2.4, 3.8 * math.min(life / 0.25, 1), 2.4) * thin * solid
		)
	end
	local glow = breath.Glow
	if glow then
		n += 1
		parts[n] = glow.Part
		glow.Part.Transparency = 1 - 0.45 * fade * arrive
		cframes[n] = place(
			glow,
			base * CFrame.new(0, 0.05, -breath.Range / 2 - 0.5),
			Vector3.new(width * 1.05, 1.2, breath.Range * math.max(arrive, 0.05))
		)
	end
	return n
end

-- Eklemler fizikten hemen önce yazılır: animasyonun o karedeki pozunun üstüne gelir.
local function applyPoses(dt: number)
	for _, cast in casts do
		local slash, breath = cast.Slash, cast.Breath
		local drop, weight = 0, 0
		if breath then
			local time = clock - breath.Start
			weight = FlamePillarPose.Weight(time, true, math.max(clock - breath.Last - HOLD, 0))
			drop = FlamePillarPose.Sample(time, true, pose)
		end
		if slash then
			local time = clock - slash.Start
			local share = FlamePillarPose.Weight(time, false)
			local low = FlamePillarPose.Sample(time, false, if breath then under else pose)
			local target = if breath then under else pose
			-- Atılma karakteri çevirmez; gövde yola burada döner.
			local look = cast.Root.CFrame.LookVector
			target.LowerTorso = CFrame.Angles(0, slash.Yaw - math.atan2(-look.X, -look.Z), 0) * target.LowerTorso
			if breath then
				-- Ulti sürerken Q: kesik bitince kılıç yeniden öne uzanır.
				for name, joint in under do
					pose[name] = pose[name]:Lerp(joint, share)
				end
				drop += (low - drop) * share
				weight = math.max(weight, share)
			else
				drop, weight = low, share
			end
		end
		local velocity = cast.Root.AssemblyLinearVelocity
		local walking = Vector3.new(velocity.X, 0, velocity.Z).Magnitude > WALKING
		local dashing = slash ~= nil and clock - slash.Start < DASH_TIME + 0.05
		cast.Lower += ((if walking and not dashing then 0 else 1) - cast.Lower) * math.min(dt * LEG_BLEND, 1)
		if dashing then
			cast.Lower = 1
		end
		local height = SkillPose.HeightScale(cast.Character, cast.Root)
		SkillPose.Write(cast.Joints, pose, drop * height, weight, weight * cast.Lower)
	end
end

-- Parçaları ve yerlerini listelere ekler, yeni uzunluğu döner. park: görünmeyen parçanın yeri.
function FlamePillarVFX.Render(now: number, parts: { BasePart }, cframes: { CFrame }, n: number, park: CFrame): number
	clock = now
	for index = #casts, 1, -1 do
		local cast = casts[index]
		if cast.Slash and now - cast.Slash.Start >= FlamePillarPose.SkillTime then
			endSlash(cast)
		end
		if cast.Breath and now - cast.Breath.Last >= HOLD + FlamePillarPose.Lower then
			endBreath(cast)
		end
		local humanoid = cast.Character:FindFirstChildOfClass("Humanoid")
		local dead = humanoid ~= nil and humanoid.Health <= 0
		if cast.Root.Parent == nil or dead or (cast.Slash == nil and cast.Breath == nil) then
			finish(index)
			continue
		end
		if cast.Sword and cast.Hand then
			n += 1
			parts[n], cframes[n] = cast.Sword.Root, cast.Hand.CFrame * cast.Grip
		end
		if cast.Slash then
			n = renderSlash(cast, cast.Slash, now, parts, cframes, n, park)
		end
		if cast.Breath then
			n = renderBreath(cast, cast.Breath, now, parts, cframes, n, park)
		end
	end
	for index = #trails, 1, -1 do
		if now - trails[index].Last >= HOLD + FADE_TIME then
			freeTrail(index)
		else
			n = renderTrail(trails[index], now, parts, cframes, n, park)
		end
	end
	return n
end

-- Yayıcılar -----------------------------------------------------------------------------------------
local function newFan(name: string, parent: Instance, park: CFrame): Fan
	local anchor = Instance.new("Part")
	anchor.Name = name
	anchor.Size = Vector3.one * 0.4
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CFrame = park
	ModelTemplate.QuietPart(anchor)
	anchor.Parent = parent
	return { Anchor = anchor, Emitters = {} }
end

-- Alev parçacığı: sarı doğar, turuncuya döner, kızıl söner. from, to: boyu (stud).
local function addFlame(fan: Fan, rate: number, from: number, to: number): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.Texture = "rbxasset://textures/particles/fire_main.dds"
	emitter.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, YELLOW),
		ColorSequenceKeypoint.new(0.35, ORANGE),
		ColorSequenceKeypoint.new(1, RED),
	})
	emitter.LightEmission = 0.6
	emitter.LightInfluence = 0
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, from),
		NumberSequenceKeypoint.new(0.45, to),
		NumberSequenceKeypoint.new(1, to * 0.35),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.6),
		NumberSequenceKeypoint.new(0.15, 0.15),
		NumberSequenceKeypoint.new(0.6, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-120, 120)
	emitter.Rate = rate
	emitter.Parent = fan.Anchor
	table.insert(fan.Emitters, emitter)
	return emitter
end

local function addSparks(fan: Fan, rate: number): ParticleEmitter
	local emitter = addFlame(fan, rate, 0.28, 0.2)
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.LightEmission = 1
	emitter.Lifetime = NumberRange.new(0.6, 1.1)
	return emitter
end

function FlamePillarVFX.Init(parent: Instance, park: CFrame)
	local ultimate = Config.Souls["soul_flame_pillar"].Ultimate
	width = (ultimate and ultimate.Width) or width
	SoulVfxKit.FillProps(swords, "FlameSword", CASTERS, parent, park)
	for _ = 1, BREATHS do
		local fan = newFan("FlameMuzzle", parent, park)
		local jet = addFlame(fan, 50, 0.9, 3)
		jet.Name = "Jet"
		jet.EmissionDirection = Enum.NormalId.Front
		jet.SpreadAngle = Vector2.new(20, 5)
		jet.Speed = NumberRange.new(12, 18)
		jet.Lifetime = NumberRange.new(0.25, 0.4)
		local sparks = addSparks(fan, 14)
		sparks.Name = "Sparks"
		sparks.EmissionDirection = Enum.NormalId.Front
		sparks.SpreadAngle = Vector2.new(24, 16)
		sparks.Speed = NumberRange.new(16, 28)
		table.insert(muzzles, fan)
	end
	for _ = 1, BREATHS + TRAILS do
		local fan = newFan("FlameField", parent, park)
		local licks = addFlame(fan, 55, 1.4, 2.8)
		licks.Name = "Licks"
		licks.Shape = Enum.ParticleEmitterShape.Box
		licks.EmissionDirection = Enum.NormalId.Top
		licks.SpreadAngle = Vector2.new(8, 8)
		licks.Speed = NumberRange.new(5, 9)
		licks.Lifetime = NumberRange.new(0.4, 0.75)
		local sparks = addSparks(fan, 12)
		sparks.Name = "Sparks"
		sparks.Shape = Enum.ParticleEmitterShape.Box
		sparks.EmissionDirection = Enum.NormalId.Top
		sparks.SpreadAngle = Vector2.new(20, 20)
		sparks.Speed = NumberRange.new(5, 11)
		table.insert(fields, fan)
	end
	SoulMesh.Reserve("Fire", TRAILS * math.ceil(2.5 * MAX_SITES) + BREATHS * (MANE + LICKS) + CASTERS * (COMET + BURST))
	for _, kind in { "FlameArc", "Crescent" } :: { SoulMesh.Kind } do
		SoulMesh.Reserve(kind, 2 * (CASTERS + BREATHS))
	end
	for _, kind in { "DragonHead", "DragonBright", "DragonGlow", "DragonJaw", "DragonJawGlow" } :: { SoulMesh.Kind } do
		SoulMesh.Reserve(kind, BREATHS)
	end
	SoulMesh.Reserve("DragonBody", BREATHS * SEGMENTS)
	SoulMesh.Reserve("DragonRidge", BREATHS * SEGMENTS)
	SoulMesh.Reserve("Ring", CASTERS)
	SoulMesh.Reserve("Puddle", TRAILS * 2 + BREATHS)
	RunService.PreSimulation:Connect(applyPoses)
end

return FlamePillarVFX
