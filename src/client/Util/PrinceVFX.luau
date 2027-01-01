--!strict
-- Mr. Prince'in görselleri (sadece istemci, hasar yok):
--   * Kick ("PrinceKick", her tekmede bir kez, oyuncuya bağlı; Direction = hedefe, Radius = uzaklığı): sağ bacağı
--     tutuşur, alevli bir hilal çizer; hilal hedefe uçar. Q'nun iki tekmesi farklıdır: biri yandan döner, öbürü tepeden iner.
--   * Impact ("FireKick", vurulan düşmanda): hilal varınca alev patlaması, çatlak, taşlar.
--   * Blaze ("PrinceBlaze", ultide bir kez, oyuncuya bağlı): bacağını yere sürterek döner; alev halesi ayaktan bele kadar
--     bedenini sarar, durunca dışa açılıp dağılır. Ulti boyunca sağ bacağı kor halinde yanar.
--     Koştukça arkasında kesintisiz bir ateş izi kalır; izi istemci oyuncunun yolundan çizer, dururken alev ayağını sarar.
--   * Step ("BurningStep", iz ve yanan düşman için 0,3 sn'de bir): düşmanın dibinde alev. İzin noktaları, yanan
--     iz çizilirken atlanır.
--   * Burst: tekme değince ve ulti tutuşunca bir an görünen beyaz ve siyah ışınlar (anime vuruş karesi).
--   * Plate ("FoodPlate", yemek yerdeyken 0,3 sn'de bir): üstü tüten tabak (assets/SoulWeapons/PrincePlate).
--     Alınınca hafifçe zıplar, küçülerek alan oyuncuya süzülür; süresi dolunca yerinde küçülür.
-- Hareket Util/PrincePose'da. Şekiller Util/SoulMesh, taş ve kıvılcımlar Util/SoulVfxKit havuzundan gelir.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local PrincePose = require(script.Parent.PrincePose)
local SkillPose = require(script.Parent.SkillPose)
local SoulMesh = require(script.Parent.SoulMesh)
local SoulVfxKit = require(script.Parent.SoulVfxKit)

type Palette = { Outer: Color3, Middle: Color3, Core: Color3 }
type Cast = {
	UserId: number,
	Character: Model,
	Root: BasePart,
	Joints: SkillPose.Joints,
	Leg: BasePart?,
	LegBottom: number, -- bacak parçasının ortasından ayak tabanına (stud)
	Lower: number, -- bacakların poz ağırlığı (yürürken 0)
	Move: PrincePose.Move,
	Start: number, -- hareketin başı
	Chained: boolean,
	Yaw: number,
	Hit: boolean,
	NextEmber: number,
	BlazeFrom: number?,
	BlazeUntil: number,
	Hoses: { SoulMesh.Shot }, -- bacağı saran kor: dış, orta, öz; dördüncüsü ayağı kaplar
	Shoe: BasePart?, -- R15 ayağı (R6'da yok)
	Flames: { SoulMesh.Shot }, -- bacaktan kopan diller: sırayla dış, öz
	Halo: { SoulMesh.Shot }, -- dönerken bedeni saran hale: iki kat, her birinde dış, orta, öz; yedincisi kontur
	Trail: Vector3, -- bacağın son hızı (yumuşatılmış); diller tersine yatar
	Foot: Vector3?,
	Seen: number,
	Blend: { [string]: CFrame }, -- önceki hareketin son pozu
	Linked: boolean,
	Arcs: { SoulMesh.Shot }, -- tekmenin hilali: dış, orta, ağız, kontur
	Swirls: { SoulMesh.Shot }, -- ultide yerde dönen kor
	Wake: Wake?, -- izin şu an uzayan parçası
	WakeFrom: Vector3?, -- o parçanın başı
	WakeCount: number,
	Still: number, -- 1 dururken, 0 koşarken
}
type Wave = {
	From: Vector3,
	To: Vector3,
	Yaw: number,
	Drop: boolean,
	Start: number,
	Arcs: { SoulMesh.Shot },
	Tail: { SoulMesh.Shot },
}
type Wake = {
	From: Vector3,
	To: Vector3,
	Start: number,
	Seed: number,
	Flames: { SoulMesh.Shot }, -- dış, orta, öz
	Ink: SoulMesh.Shot?,
	Ember: SoulMesh.Shot?, -- yerdeki kor çizgi
	Smoke: SoulMesh.Shot?,
}
type Burst = { At: Vector3, Size: number, Start: number, Turn: number, Rays: { SoulMesh.Shot } }
type Impact = {
	At: Vector3,
	Size: number,
	Start: number,
	Turn: number,
	Lit: boolean,
	Pyres: { SoulMesh.Shot }, -- dış, orta, öz
	Crowns: { SoulMesh.Shot }, -- dış, öz
	Ink: SoulMesh.Shot?,
	Smokes: { SoulMesh.Shot },
	Cracks: { SoulMesh.Shot },
	Rocks: { BasePart },
}
type Site = {
	At: Vector3,
	Radius: number,
	Start: number,
	Last: number,
	Seed: number,
	Flames: { SoulMesh.Shot },
	Ink: SoulMesh.Shot?,
}
type Plate = {
	At: Vector3,
	Start: number,
	Last: number,
	Gone: number?, -- kaybolmaya başladığı an
	Taker: BasePart?,
	Prop: SoulVfxKit.Prop?,
	Steam: SoulMesh.Shot?,
}

local FIRE: Palette = {
	Outer = Color3.fromRGB(226, 44, 10),
	Middle = Color3.fromRGB(255, 128, 20),
	Core = Color3.fromRGB(255, 232, 150),
}
-- Ultide alev daha sıcak: altın sarısı, özü neredeyse beyaz.
local HOT: Palette = {
	Outer = Color3.fromRGB(244, 78, 10),
	Middle = Color3.fromRGB(255, 172, 38),
	Core = Color3.fromRGB(255, 248, 208),
}
-- Kontur: siyah yerine çok koyu kızıl, alevin kenarı çizilmiş gibi durur.
local LINE, SMOKE = Color3.fromRGB(92, 8, 10), Color3.fromRGB(66, 52, 54)
local INK, ROCK, STEAM = Color3.fromRGB(30, 18, 14), Color3.fromRGB(92, 86, 82), Color3.fromRGB(240, 240, 236)
local UP = Vector3.yAxis
local ALONG = CFrame.Angles(-math.pi / 2, 0, 0) -- +Y'yi öne çevirir

local CASTERS, WAVES, IMPACTS, SITES, PLATES, WAKES, BURSTS = 4, 6, 8, 16, 4, 72, 6 -- aynı anda en fazla; sonrası çizilmez
local CHAIN = 0.5 -- sn; bu süre içindeki ikinci tekme Kick2'dir
local TRAVEL = 0.1 -- sn; hilalin hedefe uçması
local ARC_RADIUS, ARC_TIME = 5.2, 0.34 -- stud, sn
local FLAMES, FLAME_TALL, FLAME_PERIOD = 6, 2.3, 0.42 -- bacaktan kopan dil, stud, sn
-- Üst üste katmanlar: kısa olan daha geniştir, böylece içteki sıcak renk dıştan görünür. { genişlik, boy }
local HOSE = { { 1.16, 1.75 }, { 1.24, 1.35 }, { 1.32, 0.95 } } -- uzvun katı, stud
local LAYERS = { { 1, 1 }, { 1.05, 0.7 }, { 1.1, 0.42 } }
local WAKE_LAYERS = { { 1, 1 }, { 1.05, 0.82 }, { 1.12, 0.52 } } -- iz daha sarı yanar
local HALO_RADIUS, HALO_TALL, HALO_OPEN = 2.7, 3.7, 0.38 -- stud, stud (bele kadar), sn (dağılma)
local BLEND = 0.05 -- sn; önceki hareketten geçiş
local IMPACT_TIME, IMPACT_CRACKS, IMPACT_ROCKS = 0.55, 6, 5
local HOLD, SITE_FADE = 0.4, 0.3 -- sn (yenilenmezse söner), sn
local SITE_TALL, SITE_WIDE = 3.6, 3.4 -- stud
local BLAZE_FADE = 0.4 -- sn
local SWIRLS = 4
local WAKE_LONG, WAKE_JUMP, WAKE_WIDE, WAKE_TALL = 2.6, 20, 2.6, 3.7 -- stud; parça boyu, ışınlanma sınırı, en, boy
local WAKE_GROW, WAKE_LAP = 0.16, 1.3 -- sn (yerden yükselme), stud (komşunun üstüne binme)
local BURST_TIME, RAYS = 0.15, 8 -- sn, adet
local FRAMES = 14 -- alev saniyede bu kadar kez şekil değiştirir (elle çizilmiş kareler gibi)
local PUSH_SLAM, PUSH_LIT = 1.4, 2 -- stud; kameranın vuruşta öne atılması
local SHAKE_KICK, SHAKE_SLAM, SHAKE_LIT, SHAKE_RANGE = 0.45, 0.8, 0.9, 60
local PLATE_SIZE, PLATE_FADE, PLATE_REACH = 1.3, 0.38, 9 -- modelin katı, sn, stud (alan en fazla bu kadar uzakta)
local PLATE_OVER, PLATE_TAKEN = 0.5, 1 -- sunucunun yolladığı yarıçap: süresi doldu, biri aldı
local WALKING, LEG_BLEND = 1.5, 14 -- stud/sn, 1/sn

local PrinceVFX = {}

local plateProps: { SoulVfxKit.Prop } = {}
local casts: { Cast } = {}
local waves: { Wave } = {}
local impacts: { Impact } = {}
local sites: { Site } = {}
local plates: { Plate } = {}
local wakes: { Wake } = {}
local bursts: { Burst } = {}
local pose: { [string]: CFrame } = {}
local clock = 0
local random = Random.new()
local ease = SoulVfxKit.EaseOut

local function takeInto(list: { SoulMesh.Shot }, kind: SoulMesh.Kind, color: Color3, neon: boolean)
	local shot = SoulMesh.Take(kind, color, neon)
	if shot then
		table.insert(list, shot)
	end
end

-- Aynı şeklin üç sıcaklık katmanı: dış, orta, öz.
local function takeLayers(list: { SoulMesh.Shot }, kind: SoulMesh.Kind, palette: Palette)
	takeInto(list, kind, palette.Outer, true)
	takeInto(list, kind, palette.Middle, true)
	takeInto(list, kind, palette.Core, true)
end

-- Alevin o anki çizim karesi: hareket akar, şekil basamak basamak değişir.
local function drawn(now: number): number
	return math.floor(now * FRAMES) / FRAMES
end

local function giveWake(wake: Wake)
	SoulMesh.GiveAll(wake.Flames)
	SoulMesh.Give(wake.Ink)
	SoulMesh.Give(wake.Ember)
	SoulMesh.Give(wake.Smoke)
end

-- Bir an görünen ışınlar: beyaz ve siyah sırayla.
local function burst(now: number, at: Vector3, size: number)
	if #bursts >= BURSTS then
		return
	end
	local new: Burst = { At = at, Size = size, Start = now, Turn = random:NextNumber(0, 6.28), Rays = {} }
	for k = 1, RAYS do
		takeInto(new.Rays, "Slit", if k % 2 == 0 then INK else HOT.Core, k % 2 == 1)
	end
	table.insert(bursts, new)
end

local function blazeTime(): number
	local ultimate = Config.Souls["soul_mr_prince"].Ultimate
	return if ultimate then ultimate.Duration or 0 else 0
end

-- Oyuncu --------------------------------------------------------------------------------------------
local function release(cast: Cast)
	SkillPose.Restore(cast.Joints)
	SoulMesh.GiveAll(cast.Hoses)
	SoulMesh.GiveAll(cast.Flames)
	SoulMesh.GiveAll(cast.Halo)
	SoulMesh.GiveAll(cast.Arcs)
	SoulMesh.GiveAll(cast.Swirls)
end

local function begin(now: number, userId: number, root: BasePart, yaw: number, blazing: boolean): Cast?
	local character = root.Parent
	if character == nil or not character:IsA("Model") or #casts >= CASTERS then
		return nil
	end
	local leg = character:FindFirstChild("RightLowerLeg")
	local foot = character:FindFirstChild("RightFoot")
	if leg == nil then
		leg = character:FindFirstChild("Right Leg")
	end
	local cast: Cast = {
		UserId = userId,
		Character = character,
		Root = root,
		Joints = SkillPose.JointsOf(character),
		Leg = nil,
		LegBottom = 1,
		Shoe = nil,
		Lower = 1,
		Move = "Kick1",
		Start = now,
		Chained = false,
		Yaw = yaw,
		Hit = false,
		NextEmber = now,
		BlazeFrom = nil,
		BlazeUntil = 0,
		Hoses = {},
		Flames = {},
		Halo = {},
		Trail = Vector3.zero,
		Foot = nil,
		Seen = now,
		Blend = {},
		Linked = false,
		Arcs = {},
		Swirls = {},
		Wake = nil,
		WakeFrom = nil,
		WakeCount = 0,
		Still = 0,
	}
	if leg and leg:IsA("BasePart") then
		cast.Leg = leg
		cast.LegBottom = leg.Size.Y / 2 + (if foot and foot:IsA("BasePart") then foot.Size.Y * 0.8 else 0)
		cast.Shoe = if foot and foot:IsA("BasePart") then foot else nil
	end
	local palette = if blazing then HOT else FIRE
	takeLayers(cast.Hoses, "Hose", palette)
	takeInto(cast.Hoses, "Hose", palette.Core, true)
	for k = 1, FLAMES do
		takeInto(cast.Flames, "Lick", if k % 2 == 0 then palette.Middle else palette.Outer, true)
		takeInto(cast.Flames, "Lick", palette.Core, true)
	end
	takeLayers(cast.Halo, "Crown", palette)
	takeLayers(cast.Halo, "Crown", palette)
	takeInto(cast.Halo, "CrownInk", LINE, false)
	takeInto(cast.Arcs, "BlazeArc", palette.Outer, true)
	takeInto(cast.Arcs, "BlazeArc", palette.Middle, true)
	takeInto(cast.Arcs, "Crescent", palette.Core, true)
	takeInto(cast.Arcs, "BlazeArcInk", LINE, false)
	table.insert(casts, cast)
	return cast
end

local function castOf(userId: number, root: BasePart): Cast?
	for index, cast in casts do
		if cast.UserId == userId then
			if cast.Root == root then
				return cast
			end
			release(cast)
			table.remove(casts, index)
			return nil
		end
	end
	return nil
end

-- Yeni hareket: önceki sürüyorsa onun pozundan başlar.
local function start(cast: Cast, now: number, move: PrincePose.Move, yaw: number)
	cast.Linked = now - cast.Start < PrincePose.Time[cast.Move] and next(cast.Joints) ~= nil and now > cast.Start
	if cast.Linked then
		PrincePose.Sample(now - cast.Start, cast.Move, cast.Blend)
	end
	cast.Move, cast.Start, cast.Yaw, cast.Hit = move, now, yaw, false
end

-- yaw: hedefin yönü, distance: uzaklığı.
function PrinceVFX.Kick(now: number, userId: number, root: BasePart, yaw: number, distance: number)
	local cast = castOf(userId, root)
	local move: PrincePose.Move = "Kick1"
	local chained = false
	if cast then
		-- Q'da ikinci tekme ilkinin dönüşünden sürer; ultide tekmeler sırayla değişir.
		chained = cast.Move == "Kick1" and now - cast.Start < CHAIN
		if chained or cast.BlazeFrom and cast.Move == "Kick1" then
			move = "Kick2"
		end
	else
		cast = begin(now, userId, root, yaw, false)
	end
	if cast == nil then
		return
	end
	start(cast, now, move, yaw)
	cast.Chained = chained
	if #waves >= WAVES then
		return
	end
	local palette = if cast.BlazeFrom then HOT else FIRE
	local from = root.Position
	local wave: Wave = {
		From = from,
		To = from + Vector3.new(-math.sin(yaw), 0, -math.cos(yaw)) * distance,
		Yaw = yaw,
		Drop = move == "Kick2",
		Start = now + PrincePose.Hit[move] - 0.03,
		Arcs = {},
		Tail = {},
	}
	takeInto(wave.Arcs, "BlazeArc", palette.Outer, true)
	takeInto(wave.Arcs, "BlazeArc", palette.Middle, true)
	takeInto(wave.Arcs, "Crescent", palette.Core, true)
	takeInto(wave.Arcs, "BlazeArcInk", LINE, false)
	takeInto(wave.Tail, "TrailGlow", palette.Outer, true)
	takeInto(wave.Tail, "Trail", palette.Core, true)
	table.insert(waves, wave)
end

function PrinceVFX.Blaze(now: number, userId: number, root: BasePart, yaw: number)
	local old = castOf(userId, root)
	if old then
		release(old)
		table.remove(casts, table.find(casts, old))
	end
	local cast = begin(now, userId, root, yaw, true)
	if cast == nil then
		return
	end
	cast.Move, cast.BlazeFrom, cast.BlazeUntil = "Ignite", now, now + blazeTime()
	for k = 1, SWIRLS do
		takeInto(cast.Swirls, "Swirl", if k % 2 == 0 then HOT.Middle else HOT.Outer, true)
	end
end

-- Eklemler fizikten hemen önce yazılır: animasyonun o karedeki pozunun üstüne gelir.
local function applyPoses(dt: number)
	for _, cast in casts do
		local time = clock - cast.Start
		if time >= PrincePose.Time[cast.Move] then
			SkillPose.Restore(cast.Joints)
			continue
		end
		local weight = PrincePose.Weight(time, cast.Move, cast.Linked)
		local drop = PrincePose.Sample(time, cast.Move, pose)
		local velocity = cast.Root.AssemblyLinearVelocity
		local walking = Vector3.new(velocity.X, 0, velocity.Z).Magnitude > WALKING
		local planted = time < PrincePose.Planted[cast.Move]
		if cast.Linked and time < BLEND then
			for name, from in cast.Blend do
				pose[name] = from:Lerp(pose[name], time / BLEND)
			end
		end
		if cast.Move ~= "Ignite" and planted then
			-- Tekme karakteri çevirmez; gövde hedefe burada döner.
			local look = cast.Root.CFrame.LookVector
			pose.LowerTorso = CFrame.Angles(0, cast.Yaw - math.atan2(-look.X, -look.Z), 0) * pose.LowerTorso
		end
		cast.Lower += ((if walking then 0 else 1) - cast.Lower) * math.min(dt * LEG_BLEND, 1)
		if planted then
			cast.Lower = 1
		end
		local height = SkillPose.HeightScale(cast.Character, cast.Root)
		SkillPose.Write(cast.Joints, pose, drop * height, weight, weight * cast.Lower)
	end
end

-- Hilalin üç katmanı: plane düzleminde, ortası angle'da. clear: saydamlık.
local function drawArcs(
	arcs: { SoulMesh.Shot },
	plane: CFrame,
	angle: number,
	size: number,
	clear: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	for layer, shot in arcs do
		n += 1
		parts[n] = shot.Part
		local ink = layer == 4
		-- Kontur dış katmana yapışıktır; hilal solmaya başlayınca kalkar.
		if clear >= (if ink then 0.35 else 0.97) or size <= 0.1 then
			cframes[n] = park
			continue
		end
		shot.Part.Transparency = clear
		local wide = size * (if layer == 1 or ink then 1 elseif layer == 2 then 0.93 else 0.98)
		cframes[n] = SoulMesh.Place(
			shot,
			plane * CFrame.Angles(0, angle - 0.1 * (if ink then 2 else 3 - layer), 0),
			Vector3.new(
				wide,
				size * (if layer == 1 or ink then 1.3 elseif layer == 2 then 1.9 else 1.6),
				if layer == 3 then wide * 0.99 else wide
			)
		)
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
	local time = now - cast.Start
	local hit = PrincePose.Hit[cast.Move]
	local kicking = cast.Move ~= "Ignite"
	-- Bacağın ısısı: tekmede hemen tutuşur, ultide sürtündükçe.
	local heat = if kicking
		then math.clamp(time / 0.05, 0, 1) * (1 - math.clamp((time - hit - 0.22) / 0.2, 0, 1))
		else 0
	if cast.Chained then
		heat = math.max(heat, if time < hit then 1 else 0)
	end
	if cast.BlazeFrom then
		local since = now - cast.BlazeFrom
		local lit = math.clamp((since - PrincePose.SpinFrom) / 0.35, 0, 1)
		heat = math.max(heat, 0.85) * lit * math.clamp((cast.BlazeUntil - now) / BLAZE_FADE, 0, 1)
	end
	local leg = cast.Leg
	local sole = if leg then leg.CFrame * CFrame.new(0, -cast.LegBottom, 0) else CFrame.new(cast.Root.Position)
	if cast.Foot then
		local step = math.max(now - cast.Seen, 1 / 240)
		cast.Trail = cast.Trail:Lerp((sole.Position - cast.Foot) / step, math.min(step * 22, 1))
		local velocity = cast.Root.AssemblyLinearVelocity
		local walking = Vector3.new(velocity.X, 0, velocity.Z).Magnitude > WALKING
		cast.Still += ((if walking then 0 else 1) - cast.Still) * math.min(step * 9, 1)
	end
	cast.Foot, cast.Seen = sole.Position, now
	local bright = heat > 0.05 and leg ~= nil
	local thick = if leg then Vector3.new(leg.Size.X, 1, leg.Size.Z) else Vector3.one
	for k, shot in cast.Hoses do
		n += 1
		parts[n] = shot.Part
		if not bright then
			cframes[n] = park
			continue
		end
		local shoe = cast.Shoe
		if k > #HOSE then
			-- Ayak bilekten bükülür: parmak ucu kabuğun dışında kalmasın.
			cframes[n] = if shoe
				then SoulMesh.Place(
					shot,
					shoe.CFrame * CFrame.new(0, -shoe.Size.Y * 0.62, 0),
					Vector3.new(shoe.Size.X * 1.3, shoe.Size.Y * 3.2 * heat, shoe.Size.Z * 1.3)
				)
				else park
			continue
		end
		-- Kor ayaktan dize tırmanır; dilleri çeyrek dönüşlerle yer değiştirir.
		local layer = HOSE[k]
		local tall = layer[2] * (0.3 + 0.7 * heat) * (1 + 0.09 * math.sin(now * 23 + k * 2.1))
		cframes[n] = SoulMesh.Place(
			shot,
			sole * CFrame.new(0, -0.06 * k, 0) * CFrame.Angles(0, math.floor(now / 0.09 + k * 0.33) * math.pi / 2, 0),
			Vector3.new(thick.X * layer[1], tall, thick.Z * layer[1])
		)
	end
	-- Diller yukarı kıvrılır, hızlı bacağın arkasında uzar.
	local speed = math.min(cast.Trail.Magnitude, 60)
	local drift = UP * 9 - (if speed > 1 then cast.Trail.Unit * speed else Vector3.zero)
	local stretch = 1 + speed / 45
	for k, shot in cast.Flames do
		local index, core = math.ceil(k / 2), k % 2 == 0
		local cycle = now / FLAME_PERIOD + index / FLAMES
		local life = cycle % 1
		n += 1
		parts[n] = shot.Part
		if not bright then
			cframes[n] = park
			continue
		end
		local turn = math.floor(cycle) * 2.4 + index * 1.05
		local around = Vector3.new(math.sin(turn), 0, math.cos(turn))
		local size = math.min(life / 0.25, 1) * math.min((1 - life) / 0.35, 1)
		local tall = FLAME_TALL * (0.75 + 0.2 * (index % 3)) * stretch * heat * size * (if core then 0.55 else 1)
		local from = (sole * CFrame.new(around.X * 0.5, 0.25 + 0.9 * (index % 3) * 0.5, around.Z * 0.5)).Position
			+ UP * 0.5 * life
		shot.Part.Transparency = if core then 0 else 0.08
		cframes[n] = if tall < 0.12
			then park
			else SoulMesh.Place(
				shot,
				SoulMesh.Aim(from, drift + around * 5, around:Cross(UP)),
				Vector3.new(tall * (if core then 0.75 else 0.9), tall, tall * (if core then 1.5 else 0.9))
			)
	end
	if heat > 0.4 and now >= cast.NextEmber and leg then
		cast.NextEmber = now + (if kicking and time < hit + 0.1 then 0.05 else 0.22)
		SoulVfxKit.Embers(sole.Position, 2)
	end

	local facing = CFrame.new(cast.Root.Position) * CFrame.Angles(0, cast.Yaw, 0)
	local slam = cast.Move == "Kick2"
	if kicking and not cast.Hit and time >= hit then
		cast.Hit = true
		SoulVfxKit.Shake(
			cast.Root.Position,
			if slam then SHAKE_SLAM else SHAKE_KICK,
			SHAKE_RANGE,
			if slam then PUSH_SLAM else 0
		)
		SoulVfxKit.Dust(cast.Root.Position - UP * 2.8, if slam then 12 else 6)
		SoulVfxKit.Embers((facing * CFrame.new(0, if slam then -1 else 1, -4)).Position, 12)
	end
	-- Hilal bacağı izler: ilkinde sağdan sola, ikincisinde tepeden yere.
	local since = time - (hit - 0.05)
	local share = if kicking then math.clamp(since / ARC_TIME, 0, 1) else 1
	local swing = ease(share * 2.4, 2)
	local angle = -1.35 + 2.3 * swing
	local plane = facing * CFrame.new(0, 0.7, 0.4) * CFrame.Angles(0.12, 0, 0.1)
	if slam then
		plane = facing * CFrame.new(0, 0.6, 0) * CFrame.Angles(0, 0, -math.pi / 2)
		angle = -1.9 + 2.2 * swing
	end
	local clear = if since <= 0 then 1 else math.clamp((share - 0.45) / 0.55, 0, 1)
	local size = ARC_RADIUS * (0.8 + 0.3 * ease(share * 2, 2)) * (if slam then 1.12 else 1)
	n = drawArcs(cast.Arcs, plane, angle, size, clear, parts, cframes, n, park)
	-- Hale: ultide dönerken ayaktan bele tırmanır, durunca dışa açılıp dağılır; ikinci tekmenin dönüşünde kısa bir an.
	local from, to = PrincePose.SpinFrom, PrincePose.SpinTo
	if slam then
		from, to = PrincePose.TwirlFrom, PrincePose.TwirlTo
	end
	local climb = ease((time - from) / ((to - from) * 0.75), 2)
	local open = math.clamp((time - to) / HALO_OPEN, 0, 1)
	local wrapped = cast.Move ~= "Kick1" and time > from and open < 0.97
	-- Ultide dururken alev ayaklarının çevresinde yanar, koşunca ize karışır.
	local ring = if cast.BlazeFrom and now - cast.BlazeFrom > PrincePose.SpinTo + HALO_OPEN
		then cast.Still * heat
		else 0
	local feet = CFrame.new(cast.Root.Position - UP * 2.9)
	for k, shot in cast.Halo do
		local ink = k == 7
		local layer, second = LAYERS[(k - 1) % 3 + 1], k > 3 and not ink
		n += 1
		parts[n] = shot.Part
		if not wrapped and ring > 0.1 and not second then
			shot.Part.Transparency = 0
			cframes[n] = SoulMesh.Place(
				shot,
				feet * CFrame.Angles(0, now * 3.5, 0),
				Vector3.new(
					1.9 * layer[1],
					1.5 * ring * layer[2] * (1 + 0.14 * math.sin(drawn(now) * 31 + k % 6)),
					1.9 * layer[1]
				)
			)
			continue
		end
		if not wrapped or ink and open > 0.3 then
			cframes[n] = park
			continue
		end
		shot.Part.Transparency = 0.88 * open ^ 1.5
		local beat = 1 + 0.1 * math.sin(drawn(now) * 27 + (if ink then 1 else k) * 1.7)
		local radius = (if slam then 2.3 else HALO_RADIUS - 0.5 * climb)
			* (if second then 0.8 else 1)
			* (1 + 1.5 * ease(open, 2))
		local tall = HALO_TALL * climb * (if second then 1 else 0.68) * layer[2] * beat * (1 - 0.35 * open)
		cframes[n] = SoulMesh.Place(
			shot,
			feet * CFrame.Angles(0, time * (if second then 17 else 23) + (if second then 1.3 else 0), 0),
			Vector3.new(radius * layer[1], math.max(tall, 0.1), radius * layer[1])
		)
	end

	-- İz: son parça oyuncunun ayağına kadar uzar, dolunca yenisi onun bittiği yerden başlar.
	if cast.BlazeFrom then
		local ground = cast.Root.Position - UP * 2.95
		local wake, first = cast.Wake, cast.WakeFrom
		if now - cast.BlazeFrom < PrincePose.SpinTo or now >= cast.BlazeUntil then
			cast.Wake, cast.WakeFrom = nil, nil
		elseif first == nil or (ground - first).Magnitude > WAKE_JUMP then
			cast.Wake, cast.WakeFrom = nil, ground
		else
			local long = (ground - first).Magnitude
			if wake == nil and long > 0.5 and #wakes < WAKES then
				cast.WakeCount += 1
				local new: Wake = {
					From = first,
					To = ground,
					Start = now,
					Seed = cast.WakeCount,
					Flames = {},
					Ink = SoulMesh.Take("WallInk", LINE, false),
					Ember = SoulMesh.Take("Bead", FIRE.Outer, true),
					Smoke = if cast.WakeCount % 3 == 0 then SoulMesh.Take("Puff", SMOKE, false) else nil,
				}
				takeLayers(new.Flames, "Wall", FIRE)
				table.insert(wakes, new)
				cast.Wake, wake = new, new
			end
			if wake then
				wake.To = ground
				if long >= WAKE_LONG then
					cast.Wake, cast.WakeFrom = nil, ground
				end
			end
		end
	end

	if #cast.Swirls > 0 then
		local ground = CFrame.new(cast.Root.Position - UP * 2.85)
		local scrape = math.clamp((time - PrincePose.SpinFrom) / 0.1, 0, 1)
			* (1 - math.clamp((time - PrincePose.SpinTo) / 0.25, 0, 1))
		if kicking then
			scrape = 0
		end
		for k, shot in cast.Swirls do
			n += 1
			parts[n] = shot.Part
			if scrape <= 0.03 then
				cframes[n] = park
				continue
			end
			-- Sürtünmeden tutuşan yer: ayağın çizdiği korlar.
			shot.Part.Transparency = 1 - scrape * (0.95 - 0.1 * k)
			local wide = (3.4 + 0.5 * k) * (1 + 0.4 * (1 - scrape))
			cframes[n] = SoulMesh.Place(
				shot,
				ground * CFrame.new(0, 0.03 * k, 0) * CFrame.Angles(0, k * 1.6 + time * 26, 0),
				Vector3.new(wide, wide * 3, wide)
			)
		end
		if cast.Move == "Ignite" and not cast.Hit and time >= hit then
			cast.Hit = true
			SoulVfxKit.Shake(cast.Root.Position, SHAKE_LIT, SHAKE_RANGE, PUSH_LIT)
			burst(now, cast.Root.Position - UP * 1.6, 7)
			SoulVfxKit.Dust(cast.Root.Position - UP * 2.8, 18)
			SoulVfxKit.Embers(cast.Root.Position - UP * 2, 30)
			SoulVfxKit.Flash(now, sole.Position, 1.4)
		end
	end
	return n
end

-- Hedefe uçan hilal ----------------------------------------------------------------------------------
local function renderWave(
	wave: Wave,
	now: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local time = now - wave.Start
	local share = math.clamp(time / TRAVEL, 0, 1)
	local gone = math.clamp((time - TRAVEL) / 0.16, 0, 1)
	local line = wave.To - wave.From
	local lift = if wave.Drop then 7 * math.sin(math.pi * math.min(share * 0.85 + 0.15, 1)) else 0.4
	local at = CFrame.new(wave.From + line * share + UP * lift) * CFrame.Angles(0, wave.Yaw, 0)
	local plane = at * CFrame.new(0, 0, 2.5) * CFrame.Angles(0, 0, if wave.Drop then -math.pi / 2 else 0.35)
	n = drawArcs(
		wave.Arcs,
		plane,
		0.1,
		if time <= 0 then 0 else 3.2 + 1.6 * share,
		if share >= 1 then 1 else 0,
		parts,
		cframes,
		n,
		park
	)
	for k, shot in wave.Tail do
		n += 1
		parts[n] = shot.Part
		local long = line.Magnitude * share
		if time <= 0 or gone >= 0.95 or long < 3 then
			cframes[n] = park
			continue
		end
		shot.Part.Transparency = (if k == 1 then 0.45 else 0.1) + (if k == 1 then 0.55 else 0.9) * gone
		local wide = (if k == 1 then 3 else 2.2) * (1 - 0.4 * gone)
		cframes[n] = SoulMesh.Place(
			shot,
			CFrame.new(wave.From + UP * 0.4) * CFrame.Angles(0, wave.Yaw, 0) * ALONG * CFrame.Angles(0, time * 14, 0),
			Vector3.new(wide, long, wide)
		)
	end
	return n
end

-- at: düşmanın yeri (yerde). Tekme varana kadar bekler.
function PrinceVFX.Impact(now: number, at: Vector3, radius: number)
	if #impacts >= IMPACTS then
		return
	end
	local impact: Impact = {
		At = at,
		Size = radius,
		Start = now + PrincePose.Hit.Kick1 + TRAVEL - 0.04,
		Turn = random:NextNumber(0, 6.28),
		Lit = false,
		Pyres = {},
		Crowns = {},
		Ink = SoulMesh.Take("PyreInk", LINE, false),
		Smokes = {},
		Cracks = {},
		Rocks = SoulVfxKit.TakeBlocks(IMPACT_ROCKS, ROCK, false),
	}
	takeLayers(impact.Pyres, "Pyre", FIRE)
	takeInto(impact.Crowns, "Crown", FIRE.Outer, true)
	takeInto(impact.Crowns, "Crown", FIRE.Core, true)
	for _ = 1, 3 do
		takeInto(impact.Smokes, "Puff", SMOKE, false)
	end
	for k = 1, IMPACT_CRACKS do
		takeInto(impact.Cracks, "Slit", if k % 2 == 0 then FIRE.Middle else INK, k % 2 == 0)
	end
	table.insert(impacts, impact)
end

local function renderImpact(
	impact: Impact,
	now: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local time = now - impact.Start
	local share = time / IMPACT_TIME
	if time >= 0 and not impact.Lit then
		impact.Lit = true
		SoulVfxKit.Flash(now, impact.At + UP * 2, impact.Size * 0.6)
		SoulVfxKit.Embers(impact.At + UP * 1.5, 22)
		SoulVfxKit.Dust(impact.At, 8)
		SoulVfxKit.Shake(impact.At, SHAKE_KICK, SHAKE_RANGE)
		burst(now, impact.At + UP * 1.6, impact.Size * 2)
	end
	local hidden = time <= 0 or share >= 0.98
	local grow = ease(share * 2, 3)
	local base = CFrame.new(impact.At) * CFrame.Angles(0, impact.Turn, 0)
	local clear = math.clamp((share - 0.4) / 0.6, 0, 1)
	for k, shot in impact.Pyres do
		n += 1
		parts[n] = shot.Part
		if hidden then
			cframes[n] = park
			continue
		end
		-- Yukarı fışkıran alev: özü en son söner.
		shot.Part.Transparency = clear
		local tall = impact.Size * 2.3 * grow * LAYERS[k][2] * (1 + 0.25 * share)
		local wide = impact.Size * 1.5 * (0.5 + 0.5 * grow) * LAYERS[k][1]
		cframes[n] = SoulMesh.Place(shot, base * CFrame.Angles(0, time * 2, 0), Vector3.new(wide, tall, wide))
	end
	local ink = impact.Ink
	if ink then
		n += 1
		parts[n] = ink.Part
		cframes[n] = if hidden or clear > 0.3
			then park
			else SoulMesh.Place(
				ink,
				base * CFrame.Angles(0, time * 2, 0),
				Vector3.new(0.5 + 0.5 * grow, 2.3 / 1.5 * grow * (1 + 0.25 * share), 0.5 + 0.5 * grow)
					* impact.Size
					* 1.5
			)
	end
	for k, shot in impact.Smokes do
		n += 1
		parts[n] = shot.Part
		local puff = math.clamp((share - 0.25) / 0.75, 0, 1)
		if hidden or puff <= 0.02 then
			cframes[n] = park
			continue
		end
		-- Alevin üstünden yükselip küçülen duman.
		local size = impact.Size * 0.42 * math.sin(math.pi * math.min(puff + 0.25, 1))
		cframes[n] = SoulMesh.Place(
			shot,
			base * CFrame.Angles(0, k * 2.1, 0) * CFrame.new(0, impact.Size * (0.9 + 0.8 * puff), -impact.Size * 0.4),
			Vector3.one * math.max(size, 0.1)
		)
	end
	for k, shot in impact.Crowns do
		n += 1
		parts[n] = shot.Part
		if hidden then
			cframes[n] = park
			continue
		end
		-- Yerden dışa açılan alev tacı.
		shot.Part.Transparency = clear
		local radius = impact.Size * (0.35 + 0.75 * ease(share * 1.4, 2)) * (if k == 2 then 1.05 else 1)
		local tall = impact.Size
			* 0.8
			* math.sin(math.pi * math.min(share * 1.1 + 0.2, 1))
			* (if k == 2 then 0.45 else 1)
		cframes[n] =
			SoulMesh.Place(shot, base * CFrame.Angles(0, time * 5, 0), Vector3.new(radius, math.max(tall, 0.1), radius))
	end
	for k, shot in impact.Cracks do
		n += 1
		parts[n] = shot.Part
		if hidden then
			cframes[n] = park
			continue
		end
		shot.Part.Transparency = math.clamp((share - 0.4) / 0.6, 0, 1)
		local long = impact.Size * (0.8 + 0.5 * math.sin(k * 2.7) ^ 2) * ease(time / 0.08, 2)
		cframes[n] = SoulMesh.Place(
			shot,
			base
				* CFrame.Angles(0, k * 6.283 / IMPACT_CRACKS + 0.3 * math.sin(k * 5), 0)
				* CFrame.new(0, 0.05, -0.3 - long / 2)
				* ALONG,
			Vector3.new(0.6, long, 0.1)
		)
	end
	for k, part in impact.Rocks do
		n += 1
		parts[n] = part
		if hidden then
			cframes[n] = park
			continue
		end
		local size = (0.4 + 0.15 * (k % 3)) * math.min((1 - share) * 5, 1)
		SoulVfxKit.Fit(part, Vector3.new(size, size * 0.8, size * 1.2))
		cframes[n] = base
			* CFrame.Angles(0, k * 6.283 / IMPACT_ROCKS + 0.5, 0)
			* CFrame.new(0, 0.3 + math.max((15 + k) * time - 36 * time * time, 0), -1 - (9 + k) * time)
			* CFrame.Angles(time * 11 + k, time * 8, k)
	end
	return n
end

-- Ateş izi ------------------------------------------------------------------------------------------------
local function renderWake(
	wake: Wake,
	life: number,
	now: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local age = now - wake.Start
	local old = math.clamp(age / life, 0, 1)
	-- Topuktan geriye doğru yükselir, sonra uzun uzun alçalır: izin bütünü kuyruğa doğru incelir.
	local power = (0.35 + 0.65 * ease(age / WAKE_GROW, 2)) * (1 - old ^ 1.6) ^ 0.8
	local line = wake.To - wake.From
	local long = line.Magnitude
	local hidden = power <= 0.04 or long < 0.1
	local base = if hidden then park else SoulMesh.Aim(wake.From + line / 2, UP, -line)
	local reach = long + WAKE_LAP
	local step = drawn(now)
	-- Komşu parçalar aynı dalgayı sırayla alır: alev iz boyunca akar.
	local beat = 1 + 0.17 * math.sin(step * 15 - wake.Seed * 1.3) + 0.08 * math.sin(step * 31 + wake.Seed * 2.4)
	local tall = WAKE_TALL * power * beat * (0.9 + 0.25 * math.sin(wake.Seed * 2.7))
	local wide = WAKE_WIDE * (0.55 + 0.45 * power)
	for k, shot in wake.Flames do
		n += 1
		parts[n] = shot.Part
		cframes[n] = if hidden
			then park
			else SoulMesh.Place(shot, base, Vector3.new(wide * WAKE_LAYERS[k][1], tall * WAKE_LAYERS[k][2], reach))
	end
	local ink = wake.Ink
	if ink then
		n += 1
		parts[n] = ink.Part
		cframes[n] = if hidden or power < 0.2 then park else SoulMesh.Place(ink, base, Vector3.new(wide, tall, reach))
	end
	local ember = wake.Ember
	if ember then
		n += 1
		parts[n] = ember.Part
		ember.Part.Transparency = old ^ 2
		cframes[n] = if long < 0.1
			then park
			else SoulMesh.Place(
				ember,
				base * CFrame.new(0, 0.04, 1.2),
				Vector3.new(2 * (1 - 0.5 * old), 0.08, reach + 2.4)
			)
	end
	local smoke = wake.Smoke
	if smoke then
		n += 1
		parts[n] = smoke.Part
		local rise = math.clamp((old - 0.45) / 0.55, 0, 1)
		cframes[n] = if rise <= 0.02 or rise >= 0.98
			then park
			else SoulMesh.Place(
				smoke,
				CFrame.new(base.Position + UP * (1.1 + 2.4 * rise)) * CFrame.Angles(0, wake.Seed, 0),
				Vector3.one * math.max(1.1 * math.sin(math.pi * rise), 0.1)
			)
	end
	return n
end

local function renderBurst(shown: Burst, now: number, parts: { BasePart }, cframes: { CFrame }, n: number): number
	local share = math.clamp((now - shown.Start) / BURST_TIME, 0, 1)
	for k, shot in shown.Rays do
		n += 1
		parts[n] = shot.Part
		local turn = shown.Turn + k * 6.283 / RAYS
		local out = Vector3.new(math.sin(turn), 0.25 + 0.55 * (k % 3) / 2, math.cos(turn)).Unit
		local long = shown.Size * (0.7 + 0.45 * (k * 5 % 3) / 2) * (0.5 + 0.5 * ease(share, 2))
		-- Işınlar dışa kaçarken incelir.
		cframes[n] = SoulMesh.Place(
			shot,
			SoulMesh.Aim(shown.At + out * (long * 0.5 + shown.Size * 0.6 * share), out, UP),
			Vector3.new(0.05, long, math.max(0.55 * (1 - share), 0.05))
		)
	end
	return n
end

-- Yanan yer ve yanan düşman ----------------------------------------------------------------------------
function PrinceVFX.Step(now: number, at: Vector3, radius: number)
	local ultimate = Config.Souls["soul_mr_prince"].Ultimate
	if ultimate and radius >= (ultimate.Radius or 0) - 0.1 then
		if #wakes > 0 then
			return
		end
		for _, cast in casts do
			if cast.BlazeFrom then
				return
			end
		end
	end
	local nearest: Site?, best = nil, math.max(radius * 0.35, 0.8)
	for _, site in sites do
		local away = (site.At - at).Magnitude
		if away < best then
			nearest, best = site, away
		end
	end
	if nearest then
		nearest.Last = now
		return
	end
	if #sites >= SITES then
		return
	end
	local site: Site = {
		At = at,
		Radius = radius,
		Start = now,
		Last = now,
		Seed = random:NextNumber(0, 6.28),
		Flames = {},
		Ink = SoulMesh.Take("PyreInk", LINE, false),
	}
	takeLayers(site.Flames, "Pyre", FIRE)
	table.insert(sites, site)
end

local function renderSite(
	site: Site,
	now: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local age = now - site.Start
	local gone = math.clamp((now - site.Last - HOLD) / SITE_FADE, 0, 1)
	local power = ease(age / 0.15, 2) * (1 - gone)
	local wide = math.min(site.Radius * 0.6, SITE_WIDE)
	-- Her parça kendi hızında yükselip alçalır, sönerken içine çekilir.
	local seed = site.Seed
	local step = drawn(now)
	local base = CFrame.new(site.At) * CFrame.Angles(0, seed + 0.35 * math.sin(step * 5 + seed), 0)
	local beat = 1 + 0.16 * math.sin(step * 13 + seed) + 0.08 * math.sin(step * 29 + seed * 2)
	local high = SITE_TALL * (0.8 + 0.2 * math.sin(seed * 5)) * beat * power
	local ink = site.Ink
	if ink then
		n += 1
		parts[n] = ink.Part
		local broad = wide * (0.6 + 0.4 * power)
		cframes[n] = if power <= 0.2 then park else SoulMesh.Place(ink, base, Vector3.new(broad, high, broad))
	end
	for k, shot in site.Flames do
		n += 1
		parts[n] = shot.Part
		if power <= 0.05 then
			cframes[n] = park
			continue
		end
		local broad = wide * LAYERS[k][1] * (0.6 + 0.4 * power)
		cframes[n] = SoulMesh.Place(shot, base, Vector3.new(broad, high * LAYERS[k][2], broad))
	end
	return n
end

-- Yemek ------------------------------------------------------------------------------------------------
local function takerAt(at: Vector3): BasePart?
	local nearest: BasePart?, best = nil, PLATE_REACH
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character.PrimaryPart
		local away = if root then (root.Position - at).Magnitude else best
		if root and away < best then
			nearest, best = root, away
		end
	end
	return nearest
end

-- radius: tabağın durumu (PLATE_OVER, PLATE_TAKEN; büyüğü yerde duruyor).
function PrinceVFX.Plate(now: number, at: Vector3, radius: number)
	local leaving = radius <= PLATE_TAKEN + 0.1
	for _, plate in plates do
		if (plate.At - at).Magnitude < 1 then
			if leaving and plate.Gone == nil then
				plate.Gone = now
				plate.Taker = if radius > PLATE_OVER + 0.1 then takerAt(at) else nil
			elseif not leaving and plate.Gone == nil then
				plate.Last = now
			end
			return
		end
	end
	if leaving then
		return
	end
	if #plates >= PLATES then
		return
	end
	table.insert(plates, {
		At = at,
		Start = now,
		Last = now,
		Gone = nil,
		Taker = nil,
		Prop = SoulVfxKit.TakeProp(plateProps, PLATE_SIZE),
		Steam = SoulMesh.Take("StreamB", STEAM, false),
	})
end

local function renderPlate(plate: Plate, now: number, parts: { BasePart }, cframes: { CFrame }, n: number): number
	local age = now - plate.Start
	local at = CFrame.new(plate.At + UP * (0.7 + 0.15 * math.sin(age * 2.2))) * CFrame.Angles(0, age * 0.8, 0)
	local prop = plate.Prop
	local leave = if plate.Gone then math.clamp((now - plate.Gone) / PLATE_FADE, 0, 1) else 0
	if leave > 0 then
		-- Önce küçük bir zıplayış, sonra hızlanarak alanın göğsüne.
		local taker = plate.Taker
		local lifted = at.Position + UP * 1.1 * ease(leave * 2.5, 2)
		local pull = math.clamp((leave - 0.25) / 0.75, 0, 1) ^ 2
		local goal = if taker and taker.Parent then taker.Position + UP * 0.3 else lifted
		at = CFrame.new(lifted:Lerp(goal, pull)) * CFrame.Angles(0, age * 0.8 + 5 * leave ^ 2, 0)
		local scale = PLATE_SIZE * math.max(1 - 0.85 * pull, 0.15)
		-- ScaleTo pahalıdır; ancak göze görünür fark olunca çağrılır.
		if prop and math.abs(prop.Scale - scale) > 0.06 then
			prop.Model:ScaleTo(scale)
			prop.Scale = scale
		end
	end
	if prop then
		n += 1
		parts[n], cframes[n] = prop.Root, at
	end
	local steam = plate.Steam
	if steam then
		local life = age / 1.6 % 1
		steam.Part.Transparency = 0.45
			+ 0.55 * math.clamp(math.max(1 - life / 0.3, (life - 0.5) / 0.5, leave * 3), 0, 1)
		n += 1
		parts[n] = steam.Part
		cframes[n] = SoulMesh.Place(
			steam,
			CFrame.new(at.Position + UP * (0.5 + 0.6 * life)) * CFrame.Angles(0, math.floor(age / 1.6) * 2.4, 0),
			Vector3.new(1.1, 2, 1.1)
		)
	end
	return n
end

-- Parçaları ve yerlerini listelere ekler, yeni uzunluğu döner. park: görünmeyen parçanın yeri.
function PrinceVFX.Render(now: number, parts: { BasePart }, cframes: { CFrame }, n: number, park: CFrame): number
	clock = now
	for index = #casts, 1, -1 do
		local cast = casts[index]
		local humanoid = cast.Character:FindFirstChildOfClass("Humanoid")
		local dead = humanoid ~= nil and humanoid.Health <= 0
		local over = now - cast.Start >= PrincePose.Time[cast.Move] and now >= cast.BlazeUntil
		if cast.Root.Parent == nil or dead or over then
			release(cast)
			table.remove(casts, index)
		else
			n = renderCast(cast, now, parts, cframes, n, park)
		end
	end
	for index = #waves, 1, -1 do
		local wave = waves[index]
		if now - wave.Start >= TRAVEL + 0.16 then
			SoulMesh.GiveAll(wave.Arcs)
			SoulMesh.GiveAll(wave.Tail)
			table.remove(waves, index)
		else
			n = renderWave(wave, now, parts, cframes, n, park)
		end
	end
	for index = #impacts, 1, -1 do
		local impact = impacts[index]
		if now - impact.Start >= IMPACT_TIME then
			SoulMesh.GiveAll(impact.Pyres)
			SoulMesh.GiveAll(impact.Crowns)
			SoulMesh.Give(impact.Ink)
			SoulMesh.GiveAll(impact.Smokes)
			SoulMesh.GiveAll(impact.Cracks)
			SoulVfxKit.GiveBlocks(impact.Rocks)
			table.remove(impacts, index)
		else
			n = renderImpact(impact, now, parts, cframes, n, park)
		end
	end
	local ultimate = Config.Souls["soul_mr_prince"].Ultimate
	local life = if ultimate then ultimate.TrailDuration or 1 else 1
	for index = #wakes, 1, -1 do
		local wake = wakes[index]
		if now - wake.Start >= life then
			for _, cast in casts do
				if cast.Wake == wake then
					cast.Wake, cast.WakeFrom = nil, nil
				end
			end
			giveWake(wake)
			table.remove(wakes, index)
		else
			n = renderWake(wake, life, now, parts, cframes, n, park)
		end
	end
	for index = #bursts, 1, -1 do
		local shown = bursts[index]
		if now - shown.Start >= BURST_TIME then
			SoulMesh.GiveAll(shown.Rays)
			table.remove(bursts, index)
		else
			n = renderBurst(shown, now, parts, cframes, n)
		end
	end
	for index = #sites, 1, -1 do
		local site = sites[index]
		if now - site.Last >= HOLD + SITE_FADE then
			SoulMesh.GiveAll(site.Flames)
			SoulMesh.Give(site.Ink)
			table.remove(sites, index)
		else
			n = renderSite(site, now, parts, cframes, n, park)
		end
	end
	for index = #plates, 1, -1 do
		local plate = plates[index]
		-- Haber gelmediyse (uzaktaki oyuncu) yerinde küçülür.
		if plate.Gone == nil and now - plate.Last >= HOLD + 0.1 then
			plate.Gone = now
		end
		if plate.Gone and now - plate.Gone >= PLATE_FADE then
			if plate.Taker then
				SoulVfxKit.Embers(plate.Taker.Position, 5)
			end
			if plate.Prop then
				SoulVfxKit.GiveProp(plateProps, plate.Prop)
			end
			SoulMesh.Give(plate.Steam)
			table.remove(plates, index)
		else
			n = renderPlate(plate, now, parts, cframes, n)
		end
	end
	return n
end

function PrinceVFX.Init(parent: Instance, park: CFrame)
	SoulVfxKit.FillProps(plateProps, "PrincePlate", PLATES, parent, park)
	SoulMesh.Reserve("Hose", 4 * CASTERS)
	SoulMesh.Reserve("Lick", 2 * FLAMES * CASTERS)
	SoulMesh.Reserve("Crown", 6 * CASTERS + 2 * IMPACTS)
	SoulMesh.Reserve("Pyre", 3 * (IMPACTS + SITES))
	SoulMesh.Reserve("BlazeArc", 2 * (CASTERS + WAVES))
	SoulMesh.Reserve("BlazeArcInk", CASTERS + WAVES)
	SoulMesh.Reserve("CrownInk", CASTERS)
	SoulMesh.Reserve("PyreInk", IMPACTS + SITES)
	SoulMesh.Reserve("Wall", 3 * WAKES)
	SoulMesh.Reserve("WallInk", WAKES)
	SoulMesh.Reserve("Puff", 3 * IMPACTS + math.ceil(WAKES / 3))
	SoulMesh.Reserve("StreamB", PLATES)
	SoulMesh.Reserve("Crescent", CASTERS + WAVES)
	SoulMesh.Reserve("Trail", WAVES)
	SoulMesh.Reserve("TrailGlow", WAVES)
	SoulMesh.Reserve("Slit", IMPACTS * IMPACT_CRACKS + BURSTS * RAYS)
	SoulMesh.Reserve("Swirl", 2 * SWIRLS)
	SoulMesh.Reserve("Bead", WAKES)
	RunService.PreSimulation:Connect(applyPoses)
end

return PrinceVFX
