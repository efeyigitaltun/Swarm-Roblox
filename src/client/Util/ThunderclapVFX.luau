--!strict
-- Thunderclap'in Q görselleri (sadece istemci, hasar yok):
--   * Cast ("ThunderCast", Q'da bir kez, oyuncuya bağlı; Radius = atılma sayısı): karakter Util/ThunderclapPose hareketini
--     oynar. Belinde kın, kınında katana (assets/SoulWeapons/ThunderSheath, ThunderKatana) belirir; ayaklarında şimşek çakar.
--   * Dash ("ThunderDash", her atılmada, oyuncuya bağlı; Direction = yol, Radius = yolun boyu): kılıç çekilir, oyuncunun
--     arkasında yol boyunca şimşek uzar, yolda kesikler, vardığı yerde hilal kesik; sonuncusunda gökten yıldırım iner.
-- Parçalar Util/SoulVfxKit havuzundan gelir; yerlerini ProjectileRenderer'ın kare döngüsü taşır (Render).
local RunService = game:GetService("RunService")

local ModelTemplate = require(script.Parent.ModelTemplate)
local SkillPose = require(script.Parent.SkillPose)
local SoulVfxKit = require(script.Parent.SoulVfxKit)
local ThunderclapPose = require(script.Parent.ThunderclapPose)

type Prop = { Model: Model, Root: BasePart, Scale: number }
-- Kırık çizgi: aynı düğümlerden geçen dış (sarı) ve iç (beyaz) parçalar. Offsets: düğümlerin yana ve yukarı kayması (-1..1).
type Bolt = { Outer: { BasePart }, Core: { BasePart }, Offsets: { Vector2 }, Sway: number, Width: number }
type Cast = {
	UserId: number,
	Character: Model,
	Root: BasePart,
	Joints: SkillPose.Joints,
	Step: number, -- kaçıncı atılma, 0 = çömelme
	Left: number, -- kalan atılma
	Start: number, -- adımın başı
	Yaw: number, -- atılmanın yönü
	Lower: number, -- bacakların poz ağırlığı (yürürken 0)
	Katana: Prop?,
	Sheath: Prop?,
	Hip: BasePart?,
	HipGrip: CFrame,
	Hand: BasePart?,
	HandGrip: CFrame,
	Sparks: { Bolt },
	NextJitter: number,
}
type Arc = { Parts: { BasePart }, Frame: CFrame, Radius: number, Width: number, Delay: number }
type Shard = { Part: BasePart, From: Vector3, Way: Vector3, Length: number, Delay: number }
type Dash = {
	From: Vector3,
	To: Vector3,
	Start: number,
	Final: boolean,
	Landed: boolean,
	Yaw: number,
	Main: Bolt,
	Branches: { Bolt },
	Sky: Bolt?,
	Arcs: { Arc },
	Shards: { Shard },
	Ring: { BasePart },
	NextJitter: number,
}

local WHITE, YELLOW = Color3.fromRGB(255, 252, 232), Color3.fromRGB(255, 205, 40)
local AMBER = Color3.fromRGB(232, 132, 16)

local CASTERS = 4 -- aynı anda kılıçla çizilen oyuncu
local FOOT = Vector3.new(0, 2.9, 0) -- kökün yerden yüksekliği
-- Kabzanın bele göre yeri ve kının yatıklığı (kaynak/tc.py'deki HIP ve TILT; el buna göre uzanır), eldeki duruş.
local HIP_GRIP = CFrame.new(-0.72, 0.2, -1.05) * CFrame.Angles(math.rad(100), 0, 0)
local HAND_GRIP = CFrame.Angles(math.rad(-140), 0, 0)
local R6_HAND, R6_WAIST = CFrame.new(0, -1.02, 0), CFrame.new(0, -0.8, 0)
local JITTER = 0.04 -- sn; şimşeğin kırıkları bu aralıkla yer değiştirir
local SPARKS, SPARK_NODES, SPARK_REACH = 4, 4, 3.4 -- çömelirken: adet, parça, stud
local DASH_TIME, LINGER = 0.15, 0.24 -- sn: yol şimşeğinin uzaması, sönmesi
local PATH_NODES, PATH_SWAY, PATH_WIDTH = 13, 1.5, 0.62 -- parça, stud, stud
local BRANCHES, BRANCH_NODES = 2, 9
local BOLT_HEIGHT = 1.9 -- stud
local SKY_NODES, SKY_HEIGHT, SKY_TIME = 9, 34, 0.26
local CUTS, CUT_PARTS, CUT_TIME = 3, 8, 0.2 -- yoldaki kesikler
local SLASH_PARTS, SLASH_RADIUS, SLASH_HALF = 13, 6, 1.9 -- vardığı yerdeki hilal: adet, stud, rad
local SHARDS, SHARD_TIME = 8, 0.24
local RING, RING_TIME, RING_SIZE = 20, 0.3, 9
local TOTAL = DASH_TIME + 0.32 -- sn; atılma görselinin ömrü
local SHAKE_DASH, SHAKE_FINAL, SHAKE_RANGE = 0.3, 0.7, 55 -- stud
local WALKING, LEG_BLEND = 1.5, 12 -- stud/sn, 1/sn

local ThunderclapVFX = {}

local katanas: { Prop } = {}
local sheaths: { Prop } = {}
local casts: { Cast } = {}
local dashes: { Dash } = {}
local clock = 0
local pose: { [string]: CFrame } = {}
local random = Random.new()
local ease = SoulVfxKit.EaseOut

-- Şimşek --------------------------------------------------------------------------------------------
local function jitter(bolt: Bolt)
	for k in bolt.Offsets do
		bolt.Offsets[k] = Vector2.new(random:NextNumber(-1, 1), random:NextNumber(-0.7, 0.7))
	end
end

local function takeBolt(nodes: number, sway: number, width: number, core: boolean): Bolt
	local bolt = {
		Outer = SoulVfxKit.TakeBlocks(nodes, YELLOW, true),
		Core = if core then SoulVfxKit.TakeBlocks(nodes, WHITE, true) else {},
		Offsets = table.create(nodes, Vector2.zero),
		Sway = sway,
		Width = width,
	}
	jitter(bolt)
	return bolt
end

local function giveBolt(bolt: Bolt)
	SoulVfxKit.GiveBlocks(bolt.Outer)
	SoulVfxKit.GiveBlocks(bolt.Core)
end

-- from'dan to'ya kırık çizgi; thin: kalınlığın payı (sönerken incelir).
local function drawBolt(
	bolt: Bolt,
	from: Vector3,
	to: Vector3,
	thin: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local way = to - from
	if way.Magnitude < 0.5 or thin < 0.05 then
		n = SoulVfxKit.ParkBlocks(bolt.Outer, parts, cframes, n, park)
		return SoulVfxKit.ParkBlocks(bolt.Core, parts, cframes, n, park)
	end
	local flat = Vector3.new(way.X, 0, way.Z)
	local side = if flat.Magnitude > 0.1 then Vector3.new(-flat.Z, 0, flat.X).Unit else Vector3.xAxis
	local up = side:Cross(way.Unit)
	local count = #bolt.Offsets
	local before = from
	local width = bolt.Width * thin
	local sway = bolt.Sway * math.min(way.Magnitude / count, 1) -- kısayken düğümler birbirine girmez
	for k, offset in bolt.Offsets do
		local at = from + way * (k / count)
		if k < count then
			at += (side * offset.X + up * offset.Y) * sway
		end
		local step = at - before
		local long = step.Magnitude
		local frame = CFrame.new((before + at) / 2)
			* CFrame.Angles(0, math.atan2(-step.X, -step.Z), 0)
			* CFrame.Angles(math.asin(math.clamp(step.Y / math.max(long, 0.01), -1, 1)), 0, 0)
		local outer, core = bolt.Outer[k], bolt.Core[k]
		if outer then
			n += 1
			parts[n], cframes[n] = outer, frame
			SoulVfxKit.Fit(outer, Vector3.new(width, width * 0.7, long + width * 0.5))
		end
		if core then
			n += 1
			parts[n], cframes[n] = core, frame
			SoulVfxKit.Fit(core, Vector3.new(width * 0.5, width * 0.9, long + width * 0.3))
		end
		before = at
	end
	return n
end

-- Oyuncu --------------------------------------------------------------------------------------------
local function finish(index: number)
	local cast = casts[index]
	SkillPose.Restore(cast.Joints)
	if cast.Katana then
		table.insert(katanas, cast.Katana)
		SoulVfxKit.Park(cast.Katana.Root)
	end
	if cast.Sheath then
		table.insert(sheaths, cast.Sheath)
		SoulVfxKit.Park(cast.Sheath.Root)
	end
	for _, spark in cast.Sparks do
		giveBolt(spark)
	end
	table.remove(casts, index)
end

local function takeProp(pool: { Prop }, scale: number): Prop?
	local prop = table.remove(pool)
	if prop then
		SoulVfxKit.Unpark(prop.Root)
		if math.abs(prop.Scale - scale) > 0.02 then
			prop.Model:ScaleTo(scale)
			prop.Scale = scale
		end
	end
	return prop
end

-- count: bu Q'daki atılma sayısı.
function ThunderclapVFX.Cast(now: number, userId: number, root: BasePart, count: number): Cast?
	for index = #casts, 1, -1 do
		if casts[index].UserId == userId then
			finish(index)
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
		Step = 0,
		Left = math.max(count, 1),
		Start = now,
		Yaw = 0,
		Lower = 1,
		Katana = nil,
		Sheath = nil,
		Hip = nil,
		HipGrip = HIP_GRIP,
		Hand = nil,
		HandGrip = HAND_GRIP,
		Sparks = {},
		NextJitter = now + JITTER,
	}
	local waist, hand = character:FindFirstChild("LowerTorso"), character:FindFirstChild("RightHand")
	local torso, arm = character:FindFirstChild("Torso"), character:FindFirstChild("Right Arm")
	local scale = 1
	if waist and waist:IsA("BasePart") and hand and hand:IsA("BasePart") then
		scale = math.clamp(root.Size.Y / 2, 0.7, 1.5)
		cast.Hip, cast.Hand = waist, hand
		cast.HipGrip = CFrame.new(HIP_GRIP.Position * scale) * HIP_GRIP.Rotation
	elseif torso and torso:IsA("BasePart") and arm and arm:IsA("BasePart") then
		cast.Hip, cast.Hand = torso, arm
		cast.HipGrip, cast.HandGrip = R6_WAIST * HIP_GRIP, R6_HAND * HAND_GRIP
	end
	if cast.Hip then
		cast.Katana, cast.Sheath = takeProp(katanas, scale), takeProp(sheaths, scale)
	end
	for _ = 1, SPARKS do
		table.insert(cast.Sparks, takeBolt(SPARK_NODES, 0.55, 0.2, false))
	end
	SoulVfxKit.Dust(root.Position - FOOT, 4)
	table.insert(casts, cast)
	return cast
end

-- Eklemler fizikten hemen önce yazılır: animasyonun o karedeki pozunun üstüne gelir.
local function applyPoses(dt: number)
	for _, cast in casts do
		local time = clock - cast.Start
		local weight = ThunderclapPose.Weight(cast.Step, cast.Left, time)
		local drop = ThunderclapPose.Sample(cast.Step, cast.Left, time, pose)
		local velocity = cast.Root.AssemblyLinearVelocity
		local walking = Vector3.new(velocity.X, 0, velocity.Z).Magnitude > WALKING
		local free = cast.Step == 0 or time > ThunderclapPose.Walk
		if not free then
			-- Atılma karakteri çevirmez; gövde yola burada döner.
			local look = cast.Root.CFrame.LookVector
			pose.LowerTorso = CFrame.Angles(0, cast.Yaw - math.atan2(-look.X, -look.Z), 0) * pose.LowerTorso
		end
		cast.Lower += ((if walking and free then 0 else 1) - cast.Lower) * math.min(dt * LEG_BLEND, 1)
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
	local hip, hand = cast.Hip, cast.Hand
	if hip and hand then
		local sheathed = hip.CFrame * cast.HipGrip
		if cast.Sheath then
			n += 1
			parts[n], cframes[n] = cast.Sheath.Root, sheathed
		end
		if cast.Katana then
			local drawn = if cast.Step == 0
				then false
				elseif cast.Step == 1 and time < ThunderclapPose.Drawn then false
				else cast.Left > 0 or time < ThunderclapPose.Sheathed
			n += 1
			parts[n], cframes[n] = cast.Katana.Root, if drawn then hand.CFrame * cast.HandGrip else sheathed
		end
	end
	-- Çömelirken ayaklarından ve kınından çıkan küçük şimşekler; atılmaların arasında da çakar.
	local shift = now >= cast.NextJitter
	if shift then
		cast.NextJitter = now + JITTER
	end
	local power = if cast.Step == 0
		then math.clamp(time / 0.05, 0, 1)
		elseif cast.Left > 0 and time > ThunderclapPose.Walk then 0.8
		else 0
	local ground = cast.Root.Position - FOOT
	for k, spark in cast.Sparks do
		if shift then
			jitter(spark)
		end
		local angle = k * 1.57 + spark.Offsets[1].X * 0.7
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		n = drawBolt(
			spark,
			ground + out * 0.5 + Vector3.new(0, 1.7 + spark.Offsets[2].Y, 0),
			ground + out * SPARK_REACH * (0.8 + 0.3 * spark.Offsets[1].Y) + Vector3.new(0, 0.15, 0),
			power,
			parts,
			cframes,
			n,
			park
		)
	end
	return n
end

-- Atılma --------------------------------------------------------------------------------------------
local function addShard(dash: Dash, from: Vector3, delay: number, size: number)
	local part = SoulVfxKit.Take("Spike", if random:NextNumber() < 0.5 then YELLOW else WHITE, true)
	if part then
		local angle = random:NextNumber(0, 6.28)
		table.insert(dash.Shards, {
			Part = part,
			From = from,
			Way = Vector3.new(math.cos(angle), random:NextNumber(0, 1), math.sin(angle)).Unit,
			Length = random:NextNumber(1.2, 2.4) * size,
			Delay = delay,
		})
	end
end

local function addArc(dash: Dash, frame: CFrame, radius: number, count: number, delay: number)
	for k = 1, 3 do
		table.insert(dash.Arcs, {
			Parts = SoulVfxKit.TakeBlocks(count, if k == 1 then AMBER elseif k == 2 then YELLOW else WHITE, true),
			Frame = frame * CFrame.new(0, 0.05 * k - 0.1, 0),
			Radius = radius * (1.08 - 0.04 * k),
			Width = radius * (if k == 1 then 0.36 elseif k == 2 then 0.25 else 0.12),
			Delay = delay,
		})
	end
end

-- yaw: yolun yönü, distance: boyu (stud).
function ThunderclapVFX.Dash(now: number, userId: number, root: BasePart, yaw: number, distance: number)
	local cast: Cast?
	for _, other in casts do
		if other.UserId == userId then
			cast = other
		end
	end
	if cast == nil or cast.Left == 0 then
		cast = ThunderclapVFX.Cast(now, userId, root, 1)
	end
	local final = true
	if cast then
		cast.Step += 1
		cast.Left -= 1
		cast.Start, cast.Yaw = now, yaw
		final = cast.Left == 0
	end
	local ground = root.Position - FOOT
	local turn = CFrame.Angles(0, yaw, 0)
	local dash: Dash = {
		From = ground,
		To = ground + turn.LookVector * distance,
		Start = now,
		Final = final,
		Landed = false,
		Yaw = yaw,
		Main = takeBolt(PATH_NODES, PATH_SWAY, PATH_WIDTH, true),
		Branches = {},
		Sky = nil,
		Arcs = {},
		Shards = {},
		Ring = {},
		NextJitter = now + JITTER,
	}
	for _ = 1, BRANCHES do
		table.insert(dash.Branches, takeBolt(BRANCH_NODES, PATH_SWAY * 1.7, PATH_WIDTH * 0.4, false))
	end
	for k = 1, CUTS do
		local share = k / (CUTS + 1)
		local at = dash.From:Lerp(dash.To, share) + Vector3.new(0, 2.4, 0)
		local roll = (if k % 2 == 0 then 0.7 else -0.7) + random:NextNumber(-0.2, 0.2)
		addArc(dash, CFrame.new(at) * turn * CFrame.Angles(0, 0, roll), 3.6, CUT_PARTS, share * DASH_TIME)
		addShard(dash, at, share * DASH_TIME, 1)
	end
	SoulVfxKit.Flash(now, ground + Vector3.new(0, 1.5, 0), 1.4)
	SoulVfxKit.Dust(ground, 8)
	table.insert(dashes, dash)
end

-- Vardığı an: büyük hilal kesik, sonuncuda yıldırım ve halka.
local function land(dash: Dash, now: number)
	dash.Landed = true
	local at = dash.To + Vector3.new(0, 2.4, 0)
	local side = if dash.Final then -0.3 else random:NextNumber(-0.5, 0.5)
	local size = if dash.Final then 1.3 else 1
	addArc(
		dash,
		CFrame.new(at) * CFrame.Angles(0, dash.Yaw, 0) * CFrame.Angles(0, 0, side),
		SLASH_RADIUS * size,
		SLASH_PARTS,
		DASH_TIME - 0.03
	)
	for _ = 1, if dash.Final then SHARDS * 2 else SHARDS do
		addShard(dash, at, DASH_TIME, 1.4 * size)
	end
	SoulVfxKit.Shake(at, if dash.Final then SHAKE_FINAL else SHAKE_DASH, SHAKE_RANGE)
	SoulVfxKit.Dust(dash.To, if dash.Final then 12 else 6)
	if dash.Final then
		dash.Sky = takeBolt(SKY_NODES, 2.4, 1.3, true)
		dash.Ring = SoulVfxKit.TakeBlocks(RING, YELLOW, true)
		SoulVfxKit.Flash(now, dash.To + Vector3.new(0, 1, 0), 2.4)
		SoulVfxKit.Light(at, 6)
	end
end

local function release(index: number)
	local dash = dashes[index]
	giveBolt(dash.Main)
	for _, branch in dash.Branches do
		giveBolt(branch)
	end
	if dash.Sky then
		giveBolt(dash.Sky)
	end
	for _, arc in dash.Arcs do
		SoulVfxKit.GiveBlocks(arc.Parts)
	end
	for _, shard in dash.Shards do
		SoulVfxKit.Give("Spike", shard.Part)
	end
	SoulVfxKit.GiveBlocks(dash.Ring)
	dashes[index] = dashes[#dashes]
	dashes[#dashes] = nil
end

local function renderDash(
	dash: Dash,
	now: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local age = now - dash.Start
	if not dash.Landed and age >= DASH_TIME - 0.03 then
		land(dash, now)
	end
	local sky = dash.Sky
	if now >= dash.NextJitter then
		dash.NextJitter = now + JITTER
		jitter(dash.Main)
		for _, branch in dash.Branches do
			jitter(branch)
		end
		if sky then
			jitter(sky)
		end
	end
	-- Şimşek oyuncuyla birlikte uzar, sonra başından sönerek incelir.
	local fade = math.clamp((age - DASH_TIME) / LINGER, 0, 1)
	local lift = Vector3.new(0, BOLT_HEIGHT, 0)
	local head = dash.From:Lerp(dash.To, math.clamp(age / DASH_TIME, 0, 1)) + lift
	local tail = dash.From:Lerp(dash.To, 0.75 * fade ^ 1.5) + lift
	n = drawBolt(dash.Main, tail, head, 1 - fade, parts, cframes, n, park)
	for _, branch in dash.Branches do
		n = drawBolt(branch, tail, head, 1 - fade, parts, cframes, n, park)
	end
	if sky then
		local since = age - DASH_TIME
		local top = dash.To + Vector3.new(3, SKY_HEIGHT, 2)
		local down = top:Lerp(dash.To, ease(since / 0.04 + 0.4, 1))
		n = drawBolt(sky, top, down, 1 - math.clamp(since / SKY_TIME, 0, 1) ^ 2, parts, cframes, n, park)
	end
	for _, arc in dash.Arcs do
		local since = age - arc.Delay
		local sweep = ease(since / 0.07, 2)
		local back = math.clamp((since - 0.05) / (CUT_TIME - 0.05), 0, 1) ^ 1.5
		n = SoulVfxKit.DrawArc(
			arc.Parts,
			arc.Frame,
			arc.Radius,
			-SLASH_HALF + 2 * SLASH_HALF * back,
			-SLASH_HALF + 2 * SLASH_HALF * sweep,
			arc.Width * (1 - 0.6 * back),
			false,
			parts,
			cframes,
			n,
			park
		)
	end
	for _, shard in dash.Shards do
		local share = (age - shard.Delay) / SHARD_TIME
		n += 1
		parts[n] = shard.Part
		if share <= 0 or share >= 1 then
			cframes[n] = park
			continue
		end
		local size = Vector3.new(0.3 * (1 - share), shard.Length * (1 - 0.5 * share), 0.3 * (1 - share))
		SoulVfxKit.Fit(shard.Part, size)
		-- +Y'si dışarı bakan dönüş.
		local out = CFrame.lookAt(Vector3.zero, shard.Way).Rotation * CFrame.Angles(-math.pi / 2, 0, 0)
		cframes[n] = SoulVfxKit.SpikeCFrame(shard.From + shard.Way * (1.5 + 5 * ease(share, 2)), out, size)
	end
	if #dash.Ring > 0 then
		local spread = math.clamp((age - DASH_TIME) / RING_TIME, 0, 1)
		if spread >= 1 then
			return SoulVfxKit.ParkBlocks(dash.Ring, parts, cframes, n, park)
		end
		n = SoulVfxKit.DrawRing(
			dash.Ring,
			dash.To + Vector3.new(0, 0.1, 0),
			1.5 + RING_SIZE * ease(spread, 2.5),
			0.12,
			0.1 + 0.9 * (1 - spread),
			parts,
			cframes,
			n
		)
	end
	return n
end

-- Parçaları ve yerlerini listelere ekler, yeni uzunluğu döner. park: görünmeyen parçanın yeri.
function ThunderclapVFX.Render(now: number, parts: { BasePart }, cframes: { CFrame }, n: number, park: CFrame): number
	clock = now
	for index = #casts, 1, -1 do
		local cast = casts[index]
		local humanoid = cast.Character:FindFirstChildOfClass("Humanoid")
		local dead = humanoid ~= nil and humanoid.Health <= 0
		if cast.Root.Parent == nil or dead or ThunderclapPose.IsOver(cast.Left, now - cast.Start) then
			finish(index)
		else
			n = renderCast(cast, now, parts, cframes, n, park)
		end
	end
	for index = #dashes, 1, -1 do
		local dash = dashes[index]
		if now - dash.Start >= TOTAL then
			release(index)
		else
			n = renderDash(dash, now, parts, cframes, n, park)
		end
	end
	return n
end

local function fill(pool: { Prop }, name: string, parent: Instance, park: CFrame)
	local template = ModelTemplate.FromAssets("SoulWeapons", name, "Thunderclap")
	for _ = 1, if template then CASTERS else 0 do
		local copy, root = ModelTemplate.CloneWithRoot(template :: Instance)
		local model = copy :: Model
		model:PivotTo(park)
		model.Parent = parent
		table.insert(pool, { Model = model, Root = root, Scale = 1 })
	end
end

function ThunderclapVFX.Init(parent: Instance, park: CFrame)
	fill(katanas, "ThunderKatana", parent, park)
	fill(sheaths, "ThunderSheath", parent, park)
	RunService.PreSimulation:Connect(applyPoses)
end

return ThunderclapVFX
