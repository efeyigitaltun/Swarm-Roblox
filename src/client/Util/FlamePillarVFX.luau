--!strict
-- Flame Pillar'ın Q ve ulti görselleri (sadece istemci, hasar yok):
--   * Slash ("FlameSlash", Q'da bir kez, oyuncuya bağlı; Direction = yol, Radius = yolun boyu): elinde alevli kılıç
--     (assets/SoulWeapons/FlameSword) belirir, arkasında alevle atılır, varırken alev hilali çizer; yol tutuşur.
--   * Trail ("FlameDash", iz yandıkça 0.3 sn'de bir, yol boyunca halkalar): izi yanar tutar.
--   * Breath ("FlameCharge", ulti boyunca 0.3 sn'de bir, oyuncuya bağlı; Radius = alevin boyu): kılıcı iki elle öne
--     uzatır, namludan öne doğru sürekli alev akar. Alev oyuncunun baktığı yöne döner.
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
type Jet = { Shot: SoulMesh.Shot, Side: number, Size: number, Period: number, Phase: number }
type Breath = {
	Start: number,
	Last: number, -- son yenilenme
	Range: number,
	Jets: { Jet },
	Glow: SoulMesh.Shot?,
	Muzzle: Fan?, -- namlunun ucu
	Field: Fan?, -- yanan zemin
	Lit: boolean,
}
type Slash = {
	Start: number,
	Yaw: number,
	Arcs: { SoulMesh.Shot },
	Comet: { SoulMesh.Shot },
	Crest: { SoulMesh.Shot },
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
local UP = Vector3.yAxis

local CASTERS, BREATHS, TRAILS = 4, 3, 3 -- aynı anda kılıçla, ultide, yanan izle çizilen
local GRIP = CFrame.Angles(math.rad(-140), 0, 0) -- kaynak/fp.py'deki TILT ile aynı (sol el buna göre uzanır)
local R6_HAND = CFrame.new(0, -1.02, 0)
local TIP = CFrame.new(0, 3.4, 0) -- namlunun alev çıkan yeri
local DASH_TIME = 0.17 -- sn
local COMET, COMET_TIME = 3, 0.3 -- atılırken arkadaki alev: demet, sn
local ARCS, ARC_RADIUS, ARC_TIME = 3, 7, 0.26 -- kesik: hilal, stud, sn
local CREST = 6 -- hilalin dış kenarından savrulan alev
local SITE_GAP, MAX_SITES, SITE_SIDE = 2.7, 15, 1.7 -- izdeki alevlerin arası (stud), en çok kaç yerde, yana kayması
local TRAIL_WIDTH = 8 -- stud
local JETS = 8 -- ultideki alev akıntısı; her biri üç renk demet
-- sn; yenilenmeyen alev HOLD kadar tam yanar, FADE_TIME'da söner. Sunucu 0.3 sn'de bir yeniler: HOLD ondan büyük kalmalı.
local HOLD, FADE_TIME = 0.55, 0.3
local SHAKE_CUT, SHAKE_BREATH, SHAKE_RANGE = 0.35, 0.3, 55
local WALKING, LEG_BLEND = 1.5, 12 -- stud/sn, 1/sn

local FlamePillarVFX = {}

local swords: { SoulVfxKit.Prop } = {}
local muzzles: { Fan } = {}
local fields: { Fan } = {}
local casts: { Cast } = {}
local trails: { Trail } = {}
local clock = 0
local width = 12 -- stud; ulti alevinin genişliği (Config)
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

-- Oyuncu --------------------------------------------------------------------------------------------
local function endSlash(cast: Cast)
	local slash = cast.Slash
	if slash then
		SoulMesh.GiveAll(slash.Arcs)
		SoulMesh.GiveAll(slash.Comet)
		SoulMesh.GiveAll(slash.Crest)
		cast.Slash = nil
	end
end

local function endBreath(cast: Cast)
	local breath = cast.Breath
	if breath then
		for _, jet in breath.Jets do
			SoulMesh.Give(jet.Shot)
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
		-- Dışta kızıl-turuncu, içte sarı demet; nöbetleşe yükselirler.
		for k = 1, 2 do
			local outer = k == 1
			local color = if not outer then YELLOW elseif site % 3 == 0 then RED else ORANGE
			local shot = SoulMesh.Take("Fire", color, true)
			if shot then
				table.insert(trail.Tongues, {
					Shot = shot,
					At = at + Vector3.new(0, 0, if outer then 0 else SITE_GAP / 2),
					Tall = if outer then tall else tall * 0.62,
					Wide = if outer then 4.6 else 3,
					Period = period,
					Phase = (site * 0.37 + k * 0.5) % 1,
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
		tongue.Shot.Part.Transparency = 0.1 + 0.9 * math.clamp((life - 0.55) / 0.45, 0, 1)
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
		local slash: Slash = { Start = now, Yaw = yaw, Arcs = {}, Comet = {}, Crest = {}, Landed = false }
		takeShots(slash.Arcs, "Crescent", ARCS)
		takeShots(slash.Comet, "Fire", COMET)
		for k = 1, CREST do
			local shot = SoulMesh.Take("Fire", if k % 2 == 0 then YELLOW else ORANGE, true)
			if shot then
				table.insert(slash.Crest, shot)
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
	-- Kesik: alev hilali sağ üstten sola iner, incelerek söner.
	local since = time - FlamePillarPose.SkillCut
	if since >= 0.05 and not slash.Landed then
		slash.Landed = true
		local front = (frame * CFrame.new(0, 0, -4)).Position
		SoulVfxKit.Shake(front, SHAKE_CUT, SHAKE_RANGE)
		SoulVfxKit.Embers(front, 22)
		SoulVfxKit.Light(front, 6)
	end
	local sweep, gone = ease(since / 0.1, 2), math.clamp((since - 0.07) / (ARC_TIME - 0.07), 0, 1)
	local plane = frame
		* CFrame.new(0, 0.2, 0)
		* CFrame.Angles(0, 0, math.rad(32))
		* CFrame.Angles(0, math.rad(-70 + 95 * sweep), 0)
	local size = ARC_RADIUS * (0.7 + 0.3 * sweep + 0.12 * gone)
	local shown = since > 0 and gone < 1
	for k, shot in slash.Arcs do
		n += 1
		parts[n] = shot.Part
		if not shown then
			cframes[n] = park
			continue
		end
		local radius = size * (1.12 - 0.09 * k)
		shot.Part.Transparency = gone * gone
		cframes[n] = place(
			shot,
			plane * CFrame.Angles(0, -0.08 * k, 0) * CFrame.new(0, 0.06 * k, 0),
			Vector3.new(radius, radius * (1.4 - 0.2 * k), radius)
		)
	end
	for k, shot in slash.Crest do
		n += 1
		parts[n] = shot.Part
		if not shown then
			cframes[n] = park
			continue
		end
		-- Hilalin kenarında dışa ve savruluşun gerisine yatık diller.
		local along = (k - 0.5) / CREST
		local tall = (2.2 + 2.6 * math.sin(math.pi * along)) * (0.6 + 0.9 * gone)
		shot.Part.Transparency = 0.1 + 0.9 * gone
		cframes[n] = place(
			shot,
			plane
				* CFrame.Angles(0, math.rad(70 - 140 * along), 0)
				* CFrame.new(0, 0, -size * 0.92)
				* CFrame.Angles(0, math.rad(-38), 0)
				* CFrame.Angles(math.rad(-90), 0, 0)
				* CFrame.Angles(0, k * 2.1, 0),
			Vector3.new(2.6, tall, 2.6)
		)
	end
	return n
end

-- Ulti ----------------------------------------------------------------------------------------------
-- range: alevin boyu. Sürerken yeniden çağrılınca alev sürer.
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
	local breath: Breath = {
		Start = now,
		Last = now,
		Range = range,
		Jets = {},
		Glow = SoulMesh.Take("Puddle", SCORCH, true),
		Muzzle = table.remove(muzzles),
		Field = table.remove(fields),
		Lit = false,
	}
	for jet = 1, JETS do
		local side = (jet - 0.5) / JETS * 2 - 1
		local period = random:NextNumber(0.5, 0.62)
		for k, color in { RED, ORANGE, YELLOW } do
			local shot = SoulMesh.Take("Fire", color, true)
			if shot then
				table.insert(breath.Jets, {
					Shot = shot,
					Side = side + random:NextNumber(-0.1, 0.1),
					Size = 1.14 - 0.17 * k,
					Period = period,
					Phase = (jet * 0.382 + k / 3) % 1,
				})
			end
		end
	end
	cast.Breath = breath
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
	local age = now - breath.Start - FlamePillarPose.Aimed + 0.06
	local fade = fadeOf(breath.Last, now)
	local root = cast.Root
	local look = root.CFrame.LookVector
	local high = 3 * SkillPose.HeightScale(cast.Character, root)
	local base = CFrame.new(root.Position - UP * high) * CFrame.Angles(0, math.atan2(-look.X, -look.Z), 0)
	-- Alevin yanlara açıklığı ve boyu ilk anda öne doğru uzar.
	local reach = breath.Range * ease(age / 0.3, 2)
	local burning = age > 0 and now - breath.Last <= HOLD
	if age > 0 and not breath.Lit then
		breath.Lit = true
		local front = (base * CFrame.new(0, 2, -4)).Position
		SoulVfxKit.Shake(front, SHAKE_BREATH, SHAKE_RANGE)
		SoulVfxKit.Light(front, 7)
		SoulVfxKit.Embers(front, 20)
		if breath.Field then
			breath.Field.Anchor.Size = Vector3.new(width * 0.8, 0.6, breath.Range * 0.7)
		end
	end
	local hand = cast.Hand
	local tip = if hand then (hand.CFrame * cast.Grip * TIP).Position else (base * CFrame.new(0, high, -3)).Position
	if breath.Muzzle then
		breath.Muzzle.Anchor.CFrame = CFrame.new(tip) * base.Rotation
	end
	if breath.Field then
		breath.Field.Anchor.CFrame = base * CFrame.new(0, 0.4, -breath.Range * 0.62)
	end
	burn(breath.Muzzle, burning)
	burn(breath.Field, burning)
	-- Demetler namludan çıkar, öne akarken yanlara açılıp doğrulur ve alanın ucunda saydamlaşır.
	local muzzle = base:PointToObjectSpace(tip)
	for _, jet in breath.Jets do
		n += 1
		parts[n] = jet.Shot.Part
		local cycle = age / jet.Period + jet.Phase
		local life = cycle % 1
		if age <= 0 or fade <= 0.04 or cycle < 1 - jet.Phase then
			cframes[n] = park
			continue
		end
		local out = life ^ 0.85
		local open = 0.1 + 0.9 * out ^ 0.7
		local goal = Vector3.new(jet.Side * (width / 2 - 1.6), 0.1, math.min(3.4 - reach, muzzle.Z - 1))
		local at = Vector3.new(
			muzzle.X + (goal.X - muzzle.X) * open,
			muzzle.Y + (goal.Y - muzzle.Y) * math.min(out * 1.5, 1),
			muzzle.Z + (goal.Z - muzzle.Z) * out
		)
		local tall = (3.2 + 5.6 * open) * jet.Size * fade
		local wide = (1.2 + 5 * open) * jet.Size
		jet.Shot.Part.Transparency = 1 - (0.92 - 0.92 * math.clamp((life - 0.72) / 0.28, 0, 1)) * fade
		cframes[n] = place(
			jet.Shot,
			base
				* CFrame.new(at)
				* CFrame.Angles(0, -jet.Side * 0.35, 0)
				* CFrame.Angles(math.rad(-86 + 56 * out), 0, 0)
				* CFrame.Angles(0, math.floor(cycle) * 2.4 + jet.Phase * 6.28 + life, 0),
			Vector3.new(wide, tall, wide)
		)
	end
	local glow = breath.Glow
	if glow then
		n += 1
		parts[n] = glow.Part
		if age <= 0 or fade <= 0.04 then
			cframes[n] = park
		else
			glow.Part.Transparency = 1 - 0.4 * fade
			cframes[n] = place(
				glow,
				base * CFrame.new(0, 0.05, -1.5 - reach / 2),
				Vector3.new(width * (0.4 + 0.65 * reach / breath.Range), 1.2, reach)
			)
		end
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
		local jet = addFlame(fan, 55, 1, 4.2)
		jet.Name = "Jet"
		jet.EmissionDirection = Enum.NormalId.Front
		jet.SpreadAngle = Vector2.new(20, 5)
		jet.Speed = NumberRange.new(20, 27)
		jet.Lifetime = NumberRange.new(0.4, 0.52)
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
	SoulMesh.Reserve("Fire", TRAILS * 2 * MAX_SITES + BREATHS * 3 * JETS + CASTERS * (COMET + CREST))
	SoulMesh.Reserve("Crescent", CASTERS * ARCS)
	SoulMesh.Reserve("Puddle", TRAILS * 2 + BREATHS)
	RunService.PreSimulation:Connect(applyPoses)
end

return FlamePillarVFX
