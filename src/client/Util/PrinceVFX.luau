--!strict
-- Mr. Prince'in görselleri (sadece istemci, hasar yok):
--   * Kick ("PrinceKick", her tekmede bir kez, oyuncuya bağlı; Direction = hedefe, Radius = uzaklığı): sağ bacağı
--     tutuşur, alevli bir hilal çizer; hilal hedefe uçar. Q'nun iki tekmesi farklıdır: biri yandan döner, öbürü tepeden iner.
--   * Impact ("FireKick", vurulan düşmanda): hilal varınca alev patlaması, çatlak, taşlar.
--   * Blaze ("PrinceBlaze", ultide bir kez, oyuncuya bağlı): bacağını yere sürterek tutuşturur; ulti boyunca sağ bacağı
--     mavi özlü alevle yanar.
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
	Flames: { SoulMesh.Shot }, -- bacağın alevi: dış, orta, öz, iki tel
	Arcs: { SoulMesh.Shot }, -- tekmenin hilali: dış, orta, ağız
	Licks: { SoulMesh.Shot }, -- hilalden kopan alevler
	Swirls: { SoulMesh.Shot }, -- ultide yerde dönen kor
	Burst: { SoulMesh.Shot }, -- ultide yere vurunca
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
	Flames: { SoulMesh.Shot },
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
	Outer = Color3.fromRGB(236, 66, 14),
	Middle = Color3.fromRGB(255, 146, 28),
	Core = Color3.fromRGB(255, 238, 170),
}
-- Ultide alev daha sıcak: özü mavi.
local HOT: Palette = {
	Outer = Color3.fromRGB(255, 112, 20),
	Middle = Color3.fromRGB(40, 132, 255),
	Core = Color3.fromRGB(196, 236, 255),
}
local INK, ROCK, STEAM = Color3.fromRGB(30, 18, 14), Color3.fromRGB(92, 86, 82), Color3.fromRGB(240, 240, 236)
local UP = Vector3.yAxis
local ALONG = CFrame.Angles(-math.pi / 2, 0, 0) -- +Y'yi öne çevirir

local CASTERS, WAVES, IMPACTS, SITES, PLATES = 4, 6, 8, 30, 4 -- aynı anda en fazla; sonrası çizilmez
local CHAIN = 0.5 -- sn; bu süre içindeki ikinci tekme Kick2'dir
local TRAVEL = 0.1 -- sn; hilalin hedefe uçması
local ARC_RADIUS, ARC_TIME, LICKS = 5.4, 0.3, 4 -- stud, sn, adet
local LEG_TALL, LEG_WIDE = 4.6, 2.6 -- stud; bacağın alevi
local IMPACT_TIME, IMPACT_FLAMES, IMPACT_CRACKS, IMPACT_ROCKS = 0.5, 5, 6, 5
local HOLD, SITE_FADE, SITE_FLAMES = 0.4, 0.3, 4 -- sn (yenilenmezse söner), sn, alev adedi
local SITE_TALL = 4 -- stud
local BLAZE_FADE = 0.4 -- sn
local SWIRLS, BURST = 4, 5
local SHAKE_KICK, SHAKE_SLAM, SHAKE_STOMP, SHAKE_RANGE = 0.45, 0.8, 0.9, 60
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

local function blazeTime(): number
	local ultimate = Config.Souls["soul_mr_prince"].Ultimate
	return if ultimate then ultimate.Duration or 0 else 0
end

-- Oyuncu --------------------------------------------------------------------------------------------
local function release(cast: Cast)
	SkillPose.Restore(cast.Joints)
	SoulMesh.GiveAll(cast.Flames)
	SoulMesh.GiveAll(cast.Arcs)
	SoulMesh.GiveAll(cast.Licks)
	SoulMesh.GiveAll(cast.Swirls)
	SoulMesh.GiveAll(cast.Burst)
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
		Lower = 1,
		Move = "Kick1",
		Start = now,
		Chained = false,
		Yaw = yaw,
		Hit = false,
		NextEmber = now,
		BlazeFrom = nil,
		BlazeUntil = 0,
		Flames = {},
		Arcs = {},
		Licks = {},
		Swirls = {},
		Burst = {},
	}
	if leg and leg:IsA("BasePart") then
		cast.Leg = leg
		cast.LegBottom = leg.Size.Y / 2 + (if foot and foot:IsA("BasePart") then foot.Size.Y * 0.8 else 0)
	end
	local palette = if blazing then HOT else FIRE
	takeInto(cast.Flames, "Fire", palette.Outer, true)
	takeInto(cast.Flames, "Fire", palette.Middle, true)
	takeInto(cast.Flames, "Fire", palette.Core, true)
	takeInto(cast.Flames, "StreamAGlow", palette.Outer, true)
	takeInto(cast.Flames, "StreamB", palette.Middle, true)
	takeInto(cast.Arcs, "Crescent", palette.Outer, true)
	takeInto(cast.Arcs, "Crescent", palette.Middle, true)
	takeInto(cast.Arcs, "Edge", palette.Core, true)
	for k = 1, LICKS do
		takeInto(cast.Licks, "Fire", if k % 2 == 0 then palette.Middle else palette.Outer, true)
	end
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
	cast.Move, cast.Start, cast.Chained, cast.Yaw, cast.Hit = move, now, chained, yaw, false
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
	takeInto(wave.Arcs, "Crescent", palette.Outer, true)
	takeInto(wave.Arcs, "Crescent", palette.Middle, true)
	takeInto(wave.Arcs, "Edge", palette.Core, true)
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
		takeInto(cast.Swirls, "Swirl", if k % 2 == 0 then HOT.Middle else FIRE.Middle, true)
	end
	for k = 1, BURST do
		takeInto(
			cast.Burst,
			"Fire",
			if k % 3 == 0 then HOT.Middle elseif k % 3 == 1 then FIRE.Outer else FIRE.Middle,
			true
		)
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
		local weight = PrincePose.Weight(time, cast.Move, cast.Chained)
		local drop = PrincePose.Sample(time, cast.Move, pose)
		local velocity = cast.Root.AssemblyLinearVelocity
		local walking = Vector3.new(velocity.X, 0, velocity.Z).Magnitude > WALKING
		local planted = time < PrincePose.Planted[cast.Move]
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
		shot.Part.Transparency = if layer == 3 then clear else 0.12 + 0.88 * clear
		local wide = size * (if layer == 2 then 0.95 else 1)
		cframes[n] = SoulMesh.Place(
			shot,
			plane * CFrame.Angles(0, angle - 0.1 * (3 - layer), 0),
			Vector3.new(wide, size * (if layer == 1 then 1.5 else 1.8), wide)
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
		local lit = math.clamp((since - PrincePose.ScrapeFrom) / 0.45, 0, 1)
		heat = math.max(heat, 0.85) * lit * math.clamp((cast.BlazeUntil - now) / BLAZE_FADE, 0, 1)
	end
	local leg = cast.Leg
	local sole = if leg then leg.CFrame * CFrame.new(0, -cast.LegBottom, 0) else CFrame.new(cast.Root.Position)
	for k, shot in cast.Flames do
		n += 1
		parts[n] = shot.Part
		if heat <= 0.05 or leg == nil then
			cframes[n] = park
			continue
		end
		if k <= 3 then
			-- Alev ayaktan dize sarılır; her karede başka yöne bakar, içe doğru parlar.
			local share = if k == 1 then 1 elseif k == 2 then 0.78 else 0.52
			local beat = 0.9 + 0.12 * math.sin(now * 31 + k * 2)
			shot.Part.Transparency = if k == 1 then 0.35 elseif k == 2 then 0.15 else 0.05
			cframes[n] = SoulMesh.Place(
				shot,
				sole * CFrame.new(0, -0.15, 0) * CFrame.Angles(0, math.floor(now / 0.06 + k * 0.4) * 2.4, 0),
				Vector3.new(LEG_WIDE * share, LEG_TALL * share * beat, LEG_WIDE * share) * (0.35 + 0.65 * heat)
			)
		else
			-- Bacaktan kopup havaya kalkan teller.
			local cycle = now * 1.9 + k * 0.5
			local life = cycle % 1
			local clear = math.clamp(math.max(1 - life / 0.25, (life - 0.45) / 0.55), 0, 1)
			shot.Part.Transparency = (if k == 4 then 0.5 else 0.1) + (if k == 4 then 0.5 else 0.9) * clear
			cframes[n] = SoulMesh.Place(
				shot,
				CFrame.new(sole.Position + UP * (0.2 + 1.2 * life)) * CFrame.Angles(0, math.floor(cycle) * 2.4 + k, 0),
				Vector3.new(2, 3.4 * heat, 2)
			)
		end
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
	for k, shot in cast.Licks do
		n += 1
		parts[n] = shot.Part
		if clear >= 0.9 then
			cframes[n] = park
			continue
		end
		-- Hilalin arkasında kalan alev dilleri, dönüşün tersine yatık.
		shot.Part.Transparency = 0.15 + 0.85 * clear
		local tall = (2.2 + 0.7 * (k % 3)) * (1 - 0.3 * share)
		cframes[n] = SoulMesh.Place(
			shot,
			plane
				* CFrame.Angles(0, angle + 0.75 - 0.42 * k, 0)
				* CFrame.new(0, 0, -size * 0.93)
				* CFrame.Angles(0, 0, -math.pi / 2 + 0.3)
				* CFrame.Angles(0, k * 2 + math.floor(now / 0.06), 0),
			Vector3.new(1.6, tall, 1.6)
		)
	end

	if #cast.Swirls > 0 then
		local ground = CFrame.new(cast.Root.Position - UP * 2.85)
		local scrape = math.clamp((time - PrincePose.ScrapeFrom) / 0.1, 0, 1)
			* (1 - math.clamp((time - PrincePose.ScrapeTo) / 0.25, 0, 1))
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
			SoulVfxKit.Shake(cast.Root.Position, SHAKE_STOMP, SHAKE_RANGE)
			SoulVfxKit.Dust(cast.Root.Position - UP * 2.8, 18)
			SoulVfxKit.Embers(cast.Root.Position - UP * 2, 30)
			SoulVfxKit.Flash(now, sole.Position, 1.6)
		end
		local blow = if kicking then 1 else (time - hit) / 0.45
		for k, shot in cast.Burst do
			n += 1
			parts[n] = shot.Part
			if blow <= 0 or blow >= 0.97 then
				cframes[n] = park
				continue
			end
			-- Yere vurunca bacağından yukarı patlayan alev.
			local grow = ease(blow * 1.7, 3)
			shot.Part.Transparency = 0.1 + 0.9 * math.clamp((blow - 0.35) / 0.65, 0, 1)
			local out = k * 6.283 / BURST
			cframes[n] = SoulMesh.Place(
				shot,
				ground
					* CFrame.Angles(0, out, 0)
					* CFrame.new(0, 0, -1.4 * grow)
					* CFrame.Angles(-0.45 * grow, 0, 0)
					* CFrame.Angles(0, blow * 2 + k, 0),
				Vector3.new(3.6, 8.5 * grow * (0.75 + 0.1 * (k % 3)), 3.6)
			)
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
		Flames = {},
		Cracks = {},
		Rocks = SoulVfxKit.TakeBlocks(IMPACT_ROCKS, ROCK, false),
	}
	for k = 1, IMPACT_FLAMES do
		takeInto(
			impact.Flames,
			"Fire",
			if k == 1 then FIRE.Core elseif k % 2 == 0 then FIRE.Outer else FIRE.Middle,
			true
		)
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
	end
	local hidden = time <= 0 or share >= 0.98
	local grow = ease(share * 2, 3)
	local base = CFrame.new(impact.At) * CFrame.Angles(0, impact.Turn, 0)
	for k, shot in impact.Flames do
		n += 1
		parts[n] = shot.Part
		if hidden then
			cframes[n] = park
			continue
		end
		-- Ortada bir sütun, çevresinde dışa yatan alevler.
		local middle = k == 1
		shot.Part.Transparency = 0.08 + 0.92 * math.clamp((share - 0.3) / 0.7, 0, 1)
		local tall = impact.Size * (if middle then 2.1 else 1.5 + 0.25 * (k % 3)) * grow
		local wide = impact.Size * (if middle then 1 else 0.95) * (0.5 + 0.6 * grow)
		cframes[n] = SoulMesh.Place(
			shot,
			base
				* CFrame.Angles(0, k * 6.283 / (IMPACT_FLAMES - 1), 0)
				* CFrame.new(0, 0, if middle then 0 else -impact.Size * 0.3 * grow)
				* CFrame.Angles(if middle then 0 else -0.7 * grow, 0, 0)
				* CFrame.Angles(0, k * 1.7 + time * 3, 0),
			Vector3.new(wide, tall, wide)
		)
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
	for k = 1, SITE_FLAMES do
		takeInto(site.Flames, "Fire", if k == 2 then FIRE.Core elseif k == 4 then FIRE.Middle else FIRE.Outer, true)
	end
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
	local spread = math.min(site.Radius * 0.4, 2.4)
	for k, shot in site.Flames do
		-- İkinci dil birincinin özüdür: onunla aynı yerde, içinde yanar.
		local inner = k == 2
		local seed = if inner then 1 else k
		local cycle = age / (0.5 + 0.07 * seed) + seed * 0.31
		local life = cycle % 1
		local clear = math.clamp(math.max(1 - life / 0.2, (life - 0.55) / 0.45), 0, 1)
		n += 1
		parts[n] = shot.Part
		if power <= 0.05 or clear >= 0.97 then
			cframes[n] = park
			continue
		end
		-- Her doğuşta alanın başka yerinden kalkan alev dili.
		shot.Part.Transparency = 0.1 + 0.9 * clear
		local turn = math.floor(cycle) * 2.4 + seed * 2.1
		local tall = SITE_TALL
			* (0.6 + 0.25 * ((seed + math.floor(cycle)) % 3))
			* power
			* (0.7 + 0.3 * life)
			* (if inner then 0.62 else 1)
		local wide = (if inner then 1.4 else 2.3) * power
		cframes[n] = SoulMesh.Place(
			shot,
			base
				* CFrame.Angles(0, turn, 0)
				* CFrame.new(0, 0.2 * life, spread * (0.35 + 0.65 * math.sin(turn * 3) ^ 2)),
			Vector3.new(wide, tall, wide)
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
			SoulMesh.GiveAll(impact.Flames)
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
	SoulMesh.Reserve("Fire", CASTERS * (3 + LICKS) + BURST * 2 + IMPACTS * IMPACT_FLAMES + SITES * SITE_FLAMES)
	SoulMesh.Reserve("StreamAGlow", CASTERS)
	SoulMesh.Reserve("StreamB", CASTERS + PLATES)
	SoulMesh.Reserve("Crescent", 2 * (CASTERS + WAVES))
	SoulMesh.Reserve("Edge", CASTERS + WAVES)
	SoulMesh.Reserve("Trail", WAVES)
	SoulMesh.Reserve("TrailGlow", WAVES)
	SoulMesh.Reserve("Slit", IMPACTS * IMPACT_CRACKS)
	SoulMesh.Reserve("Swirl", 2 * SWIRLS)
	SoulMesh.Reserve("Bead", 2 * SITES)
	RunService.PreSimulation:Connect(applyPoses)
end

return PrinceVFX
