--!strict
-- Mr. Prince'in görselleri (sadece istemci, hasar yok):
--   * Kick ("PrinceKick", her tekmede bir kez, oyuncuya bağlı; Direction = hedefe, Radius = uzaklığı): sağ bacağı
--     tutuşur, alevli bir hilal çizer; hilal hedefe uçar. Q'nun iki tekmesi farklıdır: biri yandan döner, öbürü tepeden iner.
--   * Impact ("FireKick", vurulan düşmanda): hilal varınca alev patlaması, çatlak, taşlar.
--   * Blaze ("PrinceBlaze", ultide bir kez, oyuncuya bağlı): bacağını yere sürterek döner; alev halesi ayaktan bele kadar
--     bedenini sarar, durunca dışa açılıp dağılır. Ulti boyunca sağ bacağı kor halinde yanar.
--   * Step ("BurningStep", iz yandıkça ve düşman yandıkça 0,3 sn'de bir): yerde alev dilleri ve kor halinde ayak izi.
--   * Plate ("FoodPlate", yemek yerdeyken 0,3 sn'de bir): üstü tüten tabak (assets/SoulWeapons/PrincePlate).
-- Hareket Util/PrincePose'da. Şekiller Util/SoulMesh, taş ve kıvılcımlar Util/SoulVfxKit havuzundan gelir.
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
	Halo: { SoulMesh.Shot }, -- dönerken bedeni saran hale: iki kat, her birinde dış, orta, öz
	Trail: Vector3, -- bacağın son hızı (yumuşatılmış); diller tersine yatar
	Foot: Vector3?,
	Seen: number,
	Blend: { [string]: CFrame }, -- önceki hareketin son pozu
	Linked: boolean,
	Arcs: { SoulMesh.Shot }, -- tekmenin hilali: dış, orta, ağız
	Swirls: { SoulMesh.Shot }, -- ultide yerde dönen kor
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
type Impact = {
	At: Vector3,
	Size: number,
	Start: number,
	Turn: number,
	Lit: boolean,
	Pyres: { SoulMesh.Shot }, -- dış, orta, öz
	Crowns: { SoulMesh.Shot }, -- dış, öz
	Cracks: { SoulMesh.Shot },
	Rocks: { BasePart },
}
type Site = {
	At: Vector3,
	Radius: number,
	Start: number,
	Last: number,
	Yaw: number,
	Side: number,
	Flames: { SoulMesh.Shot },
	Sole: { SoulMesh.Shot },
}
type Plate = { At: Vector3, Start: number, Last: number, Prop: SoulVfxKit.Prop?, Steam: SoulMesh.Shot? }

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
local INK, ROCK, STEAM = Color3.fromRGB(30, 18, 14), Color3.fromRGB(92, 86, 82), Color3.fromRGB(240, 240, 236)
local UP = Vector3.yAxis
local ALONG = CFrame.Angles(-math.pi / 2, 0, 0) -- +Y'yi öne çevirir

local CASTERS, WAVES, IMPACTS, SITES, PLATES = 4, 6, 8, 30, 4 -- aynı anda en fazla; sonrası çizilmez
local CHAIN = 0.5 -- sn; bu süre içindeki ikinci tekme Kick2'dir
local TRAVEL = 0.1 -- sn; hilalin hedefe uçması
local ARC_RADIUS, ARC_TIME = 5.2, 0.34 -- stud, sn
local FLAMES, FLAME_TALL, FLAME_PERIOD = 6, 2.3, 0.42 -- bacaktan kopan dil, stud, sn
-- Üst üste katmanlar: kısa olan daha geniştir, böylece içteki sıcak renk dıştan görünür. { genişlik, boy }
local HOSE = { { 1.16, 1.75 }, { 1.24, 1.35 }, { 1.32, 0.95 } } -- uzvun katı, stud
local LAYERS = { { 1, 1 }, { 1.05, 0.7 }, { 1.1, 0.42 } }
local HALO_RADIUS, HALO_TALL, HALO_OPEN = 2.7, 3.7, 0.38 -- stud, stud (bele kadar), sn (dağılma)
local BLEND = 0.05 -- sn; önceki hareketten geçiş
local IMPACT_TIME, IMPACT_CRACKS, IMPACT_ROCKS = 0.55, 6, 5
local HOLD, SITE_FADE = 0.4, 0.3 -- sn (yenilenmezse söner), sn
local SITE_TALL, SITE_WIDE = 3.6, 3.4 -- stud
local BLAZE_FADE = 0.4 -- sn
local SWIRLS = 4
local SHAKE_KICK, SHAKE_SLAM, SHAKE_LIT, SHAKE_RANGE = 0.45, 0.8, 0.9, 60
local WALKING, LEG_BLEND = 1.5, 14 -- stud/sn, 1/sn

local PrinceVFX = {}

local plateProps: { SoulVfxKit.Prop } = {}
local casts: { Cast } = {}
local waves: { Wave } = {}
local impacts: { Impact } = {}
local sites: { Site } = {}
local plates: { Plate } = {}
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
	takeInto(cast.Arcs, "BlazeArc", palette.Outer, true)
	takeInto(cast.Arcs, "BlazeArc", palette.Middle, true)
	takeInto(cast.Arcs, "Crescent", palette.Core, true)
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
		if clear >= 0.97 or size <= 0.1 then
			cframes[n] = park
			continue
		end
		shot.Part.Transparency = if layer == 1 then 0.1 + 0.9 * clear else clear
		local wide = size * (if layer == 1 then 1 elseif layer == 2 then 0.93 else 0.98)
		cframes[n] = SoulMesh.Place(
			shot,
			plane * CFrame.Angles(0, angle - 0.1 * (3 - layer), 0),
			Vector3.new(
				wide,
				size * (if layer == 1 then 1.3 elseif layer == 2 then 1.9 else 1.6),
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
		SoulVfxKit.Shake(cast.Root.Position, if slam then SHAKE_SLAM else SHAKE_KICK, SHAKE_RANGE)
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
	local feet = CFrame.new(cast.Root.Position - UP * 2.9)
	for k, shot in cast.Halo do
		local layer, second = LAYERS[(k - 1) % 3 + 1], k > 3
		n += 1
		parts[n] = shot.Part
		if not wrapped then
			cframes[n] = park
			continue
		end
		shot.Part.Transparency = (if (k - 1) % 3 == 0 then 0.12 else 0.02) + 0.86 * open ^ 1.5
		local beat = 1 + 0.08 * math.sin(now * 27 + k * 1.7)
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
			SoulVfxKit.Shake(cast.Root.Position, SHAKE_LIT, SHAKE_RANGE)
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
		Cracks = {},
		Rocks = SoulVfxKit.TakeBlocks(IMPACT_ROCKS, ROCK, false),
	}
	takeLayers(impact.Pyres, "Pyre", FIRE)
	takeInto(impact.Crowns, "Crown", FIRE.Outer, true)
	takeInto(impact.Crowns, "Crown", FIRE.Core, true)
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
		shot.Part.Transparency = 0.05 + 0.95 * clear
		local tall = impact.Size * 2.3 * grow * LAYERS[k][2] * (1 + 0.25 * share)
		local wide = impact.Size * 1.5 * (0.5 + 0.5 * grow) * LAYERS[k][1]
		cframes[n] = SoulMesh.Place(shot, base * CFrame.Angles(0, time * 2, 0), Vector3.new(wide, tall, wide))
	end
	for k, shot in impact.Crowns do
		n += 1
		parts[n] = shot.Part
		if hidden then
			cframes[n] = park
			continue
		end
		-- Yerden dışa açılan alev tacı.
		shot.Part.Transparency = 0.08 + 0.92 * clear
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

-- Yanan yer ve yanan düşman ----------------------------------------------------------------------------
function PrinceVFX.Step(now: number, at: Vector3, radius: number)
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
	-- Ayak izi en yakın yanan bacağın yönüne bakar.
	local yaw, owner = random:NextNumber(0, 6.28), false
	for _, cast in casts do
		if cast.BlazeFrom and (cast.Root.Position - at).Magnitude < 14 then
			local look = cast.Root.CFrame.LookVector
			yaw, owner = math.atan2(-look.X, -look.Z), true
		end
	end
	local site: Site = {
		At = at,
		Radius = radius,
		Start = now,
		Last = now,
		Yaw = yaw,
		Side = if random:NextNumber() < 0.5 then -1 else 1,
		Flames = {},
		Sole = {},
	}
	takeLayers(site.Flames, "Pyre", FIRE)
	if owner then
		takeInto(site.Sole, "Bead", FIRE.Outer, true)
		takeInto(site.Sole, "Bead", FIRE.Outer, true)
	end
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
	local base = CFrame.new(site.At) * CFrame.Angles(0, site.Yaw, 0)
	local wide = math.min(site.Radius * 0.6, SITE_WIDE)
	-- Her parça kendi hızında yükselip alçalır, sönerken içine çekilir.
	local seed = site.Side * 1.7 + site.At.X * 0.9 + site.At.Z * 0.7
	for k, shot in site.Flames do
		n += 1
		parts[n] = shot.Part
		if power <= 0.05 then
			cframes[n] = park
			continue
		end
		local beat = 1 + 0.16 * math.sin(now * 13 + seed + k * 0.8) + 0.08 * math.sin(now * 29 + seed * 2)
		local broad = wide * LAYERS[k][1] * (0.6 + 0.4 * power)
		shot.Part.Transparency = if k == 1 then 0.1 else 0.02
		cframes[n] = SoulMesh.Place(
			shot,
			base * CFrame.Angles(0, seed * 3 + 0.35 * math.sin(now * 5 + seed), 0),
			Vector3.new(broad, SITE_TALL * (0.8 + 0.2 * math.sin(seed * 5)) * LAYERS[k][2] * beat * power, broad)
		)
	end
	for k, shot in site.Sole do
		n += 1
		parts[n] = shot.Part
		if power <= 0.05 then
			cframes[n] = park
			continue
		end
		-- Kor halinde ayak izi: taban ve topuk.
		shot.Part.Transparency = 0.1 + 0.9 * gone
		cframes[n] = SoulMesh.Place(
			shot,
			base * CFrame.new(0.5 * site.Side, 0.04, if k == 1 then -0.35 else 0.55),
			if k == 1 then Vector3.new(0.75, 0.08, 1.15) else Vector3.new(0.55, 0.08, 0.5)
		)
	end
	return n
end

-- Yemek ------------------------------------------------------------------------------------------------
function PrinceVFX.Plate(now: number, at: Vector3)
	for _, plate in plates do
		if (plate.At - at).Magnitude < 1 then
			plate.Last = now
			return
		end
	end
	if #plates >= PLATES then
		return
	end
	table.insert(plates, {
		At = at,
		Start = now,
		Last = now,
		Prop = SoulVfxKit.TakeProp(plateProps, 1.3),
		Steam = SoulMesh.Take("StreamB", STEAM, false),
	})
end

local function renderPlate(
	plate: Plate,
	now: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local age = now - plate.Start
	local at = CFrame.new(plate.At + UP * (0.7 + 0.15 * math.sin(age * 2.2))) * CFrame.Angles(0, age * 0.8, 0)
	if plate.Prop then
		n += 1
		parts[n], cframes[n] = plate.Prop.Root, at
	end
	local steam = plate.Steam
	if steam then
		local life = age / 1.6 % 1
		steam.Part.Transparency = 0.45 + 0.55 * math.clamp(math.max(1 - life / 0.3, (life - 0.5) / 0.5), 0, 1)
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
			SoulMesh.GiveAll(impact.Cracks)
			SoulVfxKit.GiveBlocks(impact.Rocks)
			table.remove(impacts, index)
		else
			n = renderImpact(impact, now, parts, cframes, n, park)
		end
	end
	for index = #sites, 1, -1 do
		local site = sites[index]
		if now - site.Last >= HOLD + SITE_FADE then
			SoulMesh.GiveAll(site.Flames)
			SoulMesh.GiveAll(site.Sole)
			table.remove(sites, index)
		else
			n = renderSite(site, now, parts, cframes, n, park)
		end
	end
	for index = #plates, 1, -1 do
		local plate = plates[index]
		if now - plate.Last >= HOLD + 0.1 then
			if plate.Prop then
				SoulVfxKit.GiveProp(plateProps, plate.Prop)
			end
			SoulMesh.Give(plate.Steam)
			table.remove(plates, index)
		else
			n = renderPlate(plate, now, parts, cframes, n, park)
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
	SoulMesh.Reserve("StreamB", PLATES)
	SoulMesh.Reserve("Crescent", CASTERS + WAVES)
	SoulMesh.Reserve("Trail", WAVES)
	SoulMesh.Reserve("TrailGlow", WAVES)
	SoulMesh.Reserve("Slit", IMPACTS * IMPACT_CRACKS)
	SoulMesh.Reserve("Swirl", 2 * SWIRLS)
	SoulMesh.Reserve("Bead", 2 * SITES)
	RunService.PreSimulation:Connect(applyPoses)
end

return PrinceVFX
