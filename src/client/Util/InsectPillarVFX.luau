--!strict
-- Insect Pillar'ın Q görselleri (sadece istemci, hasar yok):
--   * Cast ("InsectCast", Q'da bir kez, oyuncuya bağlı; Direction = en yakın hedef, Radius = menzil): karakter
--     Util/InsectPillarPose hareketini oynar, elinde ince koyu kılıç (assets/SoulWeapons/InsectNeedle) belirir, hamlede
--     dönen hilaller savrulur. Sırtında tüylü siyah-mor kanatlar açılır; zehir sürdükçe küçülür, zehir bitince kaybolur.
--   * Stab ("StingerStab", hedef başına bir kez, Cast'ten hemen sonra gelir; Radius = hedefin boyu): kanattan bir tüy
--     kavis çizip hedefe saplanır; zehir sıçrar, yerde kısa süre mor birikinti kalır.
-- Şekiller Util/SoulMesh'ten; mesh kurulamazsa tüy, damla ve birikinti havuzdaki düz parçalara düşer, kanat çizilmez.
-- Parçaların yerini ProjectileRenderer'ın kare döngüsü taşır (Render).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local InsectPillarPose = require(script.Parent.InsectPillarPose)
local ModelTemplate = require(script.Parent.ModelTemplate)
local SkillPose = require(script.Parent.SkillPose)
local SoulMesh = require(script.Parent.SoulMesh)
local SoulVfxKit = require(script.Parent.SoulVfxKit)

type Shot = { Kind: SoulMesh.Kind, Part: BasePart, Mesh: boolean, Left: boolean }
type Cast = {
	UserId: number,
	Character: Model,
	Root: BasePart,
	Start: number,
	Yaw: number, -- hedefin yönü
	Range: number,
	Joints: SkillPose.Joints,
	Posing: boolean,
	Lower: number, -- bacakların poz ağırlığı (yürürken 0)
	Needle: SoulVfxKit.Prop?,
	Hand: BasePart?,
	Grip: CFrame,
	Torso: BasePart,
	Wings: { Shot },
	Swirl: { Shot },
	Floor: Shot?,
	Thrust: boolean,
}
type Drop = { Shot: Shot, Way: Vector3, Length: number }
type Hit = {
	Ground: Vector3,
	From: Vector3, -- tüyün kanattan çıktığı yer
	Bend: Vector3, -- kavisin tepesi
	Start: number, -- saplama anı
	Size: number,
	Struck: boolean,
	Spin: number,
	Feather: { Shot },
	Drops: { Drop },
	Ring: Shot?,
	Puddle: Shot?,
}

local INK, PLUM = Color3.fromRGB(38, 24, 58), Color3.fromRGB(82, 46, 132)
local ORCHID, LILAC = Color3.fromRGB(132, 84, 196), Color3.fromRGB(176, 104, 255)
local PALE, VENOM = Color3.fromRGB(232, 206, 255), Color3.fromRGB(110, 40, 180)

local POISON_TIME = (Config.Souls["soul_insect_pillar"].Passive :: any).PoisonDuration :: number

local CASTERS, HITS = 4, 20 -- aynı anda çizilen oyuncu ve hedef
local DROPS, SWIRLS = 5, 3
local FALLBACK: { [SoulMesh.Kind]: "Spike" | "Block" } = { Feather = "Spike", Drop = "Spike", Puddle = "Block" }
local WINGS: { { Kind: SoulMesh.Kind, Color: Color3, Neon: boolean } } = {
	{ Kind = "WingDark", Color = INK, Neon = false },
	{ Kind = "WingMid", Color = PLUM, Neon = false },
	{ Kind = "WingLight", Color = ORCHID, Neon = false },
	{ Kind = "WingGlow", Color = LILAC, Neon = true },
}
local SHOTS: { [SoulMesh.Kind]: number } = {
	Feather = HITS,
	FeatherGlow = HITS,
	Crescent = CASTERS * SWIRLS,
	Drop = HITS * DROPS,
	Ring = HITS + CASTERS,
	Puddle = HITS,
}
local GRIP = CFrame.Angles(math.pi, 0, 0) -- kılıç kolun uzantısında
local R6_HAND = CFrame.new(0, -1.02, 0)
local FOOT = Vector3.new(0, 2.9, 0) -- kökün yerden yüksekliği
local UP = Vector3.yAxis

-- Kanatlar: gövdedeki yeri, açılış boyu, en küçük boyu (zehir bitmeden hemen önce), açılma ve kapanma süresi (sn).
local BACK = CFrame.new(0, 0.3, 0.6)
local WING_SIZE, WING_LAST, OPEN_TIME, CLOSE_TIME = 1.75, 0.22, 0.14, 0.2
local WING_REST, FLAP_ANGLE, FLAP_SPEED = math.rad(24), math.rad(9), 4.2 -- rad, rad, rad/sn

-- Kılıcın ucundan savrulan hilaller: boyu, gittiği yer (stud), dönüşü (rad), ömrü (sn).
local SWIRL_SIZE, SWIRL_REACH, SWIRL_SPIN, SWIRL_TIME = 3.8, 8, 5, 0.3
local FLOOR_TIME = 0.4
-- Fırlayan tüy: boyu (stud), uçuşu, saplı kaldığı süre (sn).
local FEATHER_LONG, FLY_TIME, STICK_TIME = 4, 0.13, 0.55
local SPREAD = 0.12 -- sn; tüyler bu aralıkta art arda saplanır
local RING_TIME, DROP_TIME, PUDDLE_TIME = 0.34, 0.4, 1.1 -- sn
local RING_SIZE, PUDDLE_SIZE = 4.6, 2.4 -- hedefin boyunun katı
local SMOKE, SPARKS, CAST_SPARKS = 3, 6, 14 -- parçacık
local SHAKE_CAST, SHAKE_HIT, SHAKE_RANGE = 0.3, 0.14, 45
local POSE_TIME = 0.55 -- sn; sonra sadece kanatlar kalır
local CAST_TIME = InsectPillarPose.Stab + POISON_TIME
local WALKING, LEG_BLEND = 1.5, 12 -- stud/sn, 1/sn

local InsectPillarVFX = {}

local needles: { SoulVfxKit.Prop } = {}
type Pool = { [SoulMesh.Kind]: { BasePart } }
local shots: Pool = {}
local leftShots: Pool = {}
local meshes: { [SoulMesh.Kind]: SoulMesh.Template }? = nil
local leftMeshes: { [SoulMesh.Kind]: SoulMesh.Template }? = nil
local venomAnchor: BasePart
local smoke: ParticleEmitter
local sparks: ParticleEmitter
local casts: { Cast } = {}
local hits: { Hit } = {}
local clock = 0
local pose: { [string]: CFrame } = {}
local random = Random.new()
local ease = SoulVfxKit.EaseOut

local function takeShot(kind: SoulMesh.Kind, color: Color3, neon: boolean, left: boolean?): Shot?
	if meshes then
		local pool = (if left then leftShots else shots)[kind]
		local part = if pool then table.remove(pool) else nil
		if part == nil then
			return nil
		end
		SoulVfxKit.Unpark(part)
		part.Color, part.Transparency = color, 0
		part.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
		return { Kind = kind, Part = part, Mesh = true, Left = left == true }
	end
	local plain = FALLBACK[kind]
	local part = if plain then SoulVfxKit.Take(plain, color, neon) else nil
	return if part then { Kind = kind, Part = part, Mesh = false, Left = false } else nil
end

local function giveShot(shot: Shot?)
	if shot == nil then
		return
	elseif shot.Mesh then
		table.insert((if shot.Left then leftShots else shots)[shot.Kind], shot.Part)
		SoulVfxKit.Park(shot.Part)
	else
		SoulVfxKit.Give(FALLBACK[shot.Kind], shot.Part)
	end
end

local function giveAll(list: { Shot })
	for _, shot in list do
		giveShot(shot)
	end
	table.clear(list)
end

-- Şekli frame'in köküne oturtur; scale: birim şeklin eksen eksen katı.
local function place(shot: Shot, frame: CFrame, scale: Vector3): CFrame
	local source = if shot.Left then leftMeshes else meshes
	local template = if source then source[shot.Kind] else nil
	if shot.Mesh and template then
		SoulVfxKit.Fit(shot.Part, template.Size * scale)
		return frame * CFrame.new(template.Offset * scale)
	end
	if shot.Kind == "Puddle" then
		SoulVfxKit.Fit(shot.Part, Vector3.new(scale.X * 0.7, 0.08, scale.Z * 0.7))
		return frame
	end
	local size = Vector3.new(scale.X * 0.25, scale.Y, scale.Z * 0.25)
	SoulVfxKit.Fit(shot.Part, size)
	return SoulVfxKit.SpikeCFrame(frame.Position, frame.Rotation, size)
end

-- Dibi from'da, +Y'si along yönünde; yassı yüzü hint'e bakar.
local function aim(from: Vector3, along: Vector3, hint: Vector3): CFrame
	local y = if along.Magnitude > 0.01 then along.Unit else UP
	local flat = hint - y * hint:Dot(y)
	local z = if flat.Magnitude > 0.01 then flat.Unit else y:Cross(Vector3.xAxis).Unit
	return CFrame.fromMatrix(from, y:Cross(z), y, z)
end

local function venom(position: Vector3, clouds: number, count: number)
	venomAnchor.CFrame = CFrame.new(position)
	smoke:Emit(clouds)
	sparks:Emit(count)
end

-- Oyuncu --------------------------------------------------------------------------------------------
local function endPose(cast: Cast)
	if not cast.Posing then
		return
	end
	cast.Posing = false
	SkillPose.Restore(cast.Joints)
	if cast.Needle then
		SoulVfxKit.GiveProp(needles, cast.Needle)
		cast.Needle = nil
	end
	giveAll(cast.Swirl)
	giveShot(cast.Floor)
	cast.Floor = nil
end

local function finish(index: number)
	local cast = casts[index]
	endPose(cast)
	giveAll(cast.Wings)
	table.remove(casts, index)
end

-- range: saplamanın menzili (yerdeki halka).
function InsectPillarVFX.Cast(now: number, userId: number, root: BasePart, yaw: number, range: number)
	for index = #casts, 1, -1 do
		if casts[index].UserId == userId then
			finish(index)
		end
	end
	local character = root.Parent
	if character == nil or not character:IsA("Model") then
		return
	end
	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
	local cast: Cast = {
		UserId = userId,
		Character = character,
		Root = root,
		Start = now,
		Yaw = yaw,
		Range = range,
		Joints = SkillPose.JointsOf(character),
		Posing = true,
		Lower = 1,
		Needle = nil,
		Hand = nil,
		Grip = GRIP,
		Torso = if torso and torso:IsA("BasePart") then torso else root,
		Wings = {},
		Swirl = {},
		Floor = takeShot("Ring", VENOM, true),
		Thrust = false,
	}
	local hand, arm = character:FindFirstChild("RightHand"), character:FindFirstChild("Right Arm")
	if hand and hand:IsA("BasePart") then
		cast.Hand = hand
		cast.Needle = SoulVfxKit.TakeProp(needles, math.clamp(root.Size.Y / 2, 0.7, 1.5))
	elseif arm and arm:IsA("BasePart") then
		cast.Hand, cast.Grip = arm, R6_HAND * GRIP
		cast.Needle = SoulVfxKit.TakeProp(needles, 1)
	end
	for _, layer in WINGS do
		for _, left in { false, true } do
			local wing = takeShot(layer.Kind, layer.Color, layer.Neon, left)
			if wing then
				table.insert(cast.Wings, wing)
			end
		end
	end
	for k = 1, SWIRLS do
		local crescent = takeShot("Crescent", if k == 2 then PALE else LILAC, true)
		if crescent then
			table.insert(cast.Swirl, crescent)
		end
	end
	SoulVfxKit.Dust(root.Position - FOOT, 3)
	table.insert(casts, cast)
end

-- Eklemler fizikten hemen önce yazılır: animasyonun o karedeki pozunun üstüne gelir.
local function applyPoses(dt: number)
	for _, cast in casts do
		if not cast.Posing then
			continue
		end
		local time = clock - cast.Start
		local weight = InsectPillarPose.Weight(time)
		local drop = InsectPillarPose.Sample(time, pose)
		if time < InsectPillarPose.Turned then
			-- Q karakteri çevirmez; gövde hedefe burada döner.
			local look = cast.Root.CFrame.LookVector
			pose.LowerTorso = CFrame.Angles(0, cast.Yaw - math.atan2(-look.X, -look.Z), 0) * pose.LowerTorso
		end
		local velocity = cast.Root.AssemblyLinearVelocity
		local walking = Vector3.new(velocity.X, 0, velocity.Z).Magnitude > WALKING
		cast.Lower += ((if walking and time > InsectPillarPose.Turned then 0 else 1) - cast.Lower) * math.min(
			dt * LEG_BLEND,
			1
		)
		local height = SkillPose.HeightScale(cast.Character, cast.Root)
		SkillPose.Write(cast.Joints, pose, drop * height, weight, weight * cast.Lower)
	end
end

local function renderThrust(
	cast: Cast,
	time: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	if cast.Needle and cast.Hand then
		n += 1
		parts[n], cframes[n] = cast.Needle.Root, cast.Hand.CFrame * cast.Grip
	end
	local base = CFrame.new(cast.Root.Position) * CFrame.Angles(0, cast.Yaw, 0)
	local since = time - InsectPillarPose.Stab + 0.02
	if since >= 0 and not cast.Thrust then
		cast.Thrust = true
		local front = (base * CFrame.new(0, 0.6, -4)).Position
		venom(front, 0, CAST_SPARKS)
		SoulVfxKit.Shake(front, SHAKE_CAST, SHAKE_RANGE)
	end
	-- Hilaller kılıcın ekseni etrafında dönerek öne açılır.
	for k, shot in cast.Swirl do
		local share = (since - (k - 1) * 0.03) / SWIRL_TIME
		n += 1
		parts[n] = shot.Part
		if share <= 0 or share >= 1 then
			cframes[n] = park
			continue
		end
		local push = ease(share, 2.2)
		local size = SWIRL_SIZE * (0.45 + 0.75 * push) * (1 - 0.12 * k)
		shot.Part.Transparency = share ^ 2.5
		cframes[n] = place(
			shot,
			base
				* CFrame.new(0, 0.5, -2.5 - SWIRL_REACH * push - 0.5 * k)
				* CFrame.Angles(0, 0, 2.1 * k + SWIRL_SPIN * push)
				* CFrame.Angles(math.rad(62), 0, 0),
			Vector3.new(size, 3 * size, size)
		)
	end
	-- Yerde menzile kadar açılan halka.
	local floor = cast.Floor
	if floor then
		local share = since / FLOOR_TIME
		n += 1
		parts[n] = floor.Part
		if share <= 0 or share >= 1 then
			cframes[n] = park
		else
			local wide = math.max(2 * cast.Range * ease(share, 2.5), 1)
			floor.Part.Transparency = 0.35 + 0.65 * share * share
			cframes[n] = place(floor, CFrame.new(cast.Root.Position - FOOT + UP * 0.15), Vector3.new(wide, 12, wide))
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
	local time = now - cast.Start
	if cast.Posing then
		if time >= POSE_TIME then
			endPose(cast)
		else
			n = renderThrust(cast, time, parts, cframes, n, park)
		end
	end
	-- Kanatların boyu zehrin kalan süresidir.
	local left = math.clamp((CAST_TIME - time) / POISON_TIME, 0, 1)
	local open = ease(time / OPEN_TIME, 2.5)
	local close = math.clamp((CAST_TIME - time) / CLOSE_TIME, 0, 1)
	local body = math.clamp(cast.Torso.Size.X / 2, 0.6, 1.6)
	local size = WING_SIZE * body * (WING_LAST + (1 - WING_LAST) * left) * (0.3 + 0.7 * open) * close
	-- Hamlede geriye savrulur, sonra yavaşça çırpar.
	local sweep = WING_REST
		+ math.rad(50) * (1 - open)
		- math.rad(16) * math.exp(-((time - 0.16) / 0.08) ^ 2)
		+ FLAP_ANGLE * math.sin(math.max(time - 0.2, 0) * FLAP_SPEED)
		+ math.rad(40) * (1 - close)
	local hinge = cast.Torso.CFrame * CFrame.new(BACK.Position * body)
	for _, wing in cast.Wings do
		n += 1
		parts[n] = wing.Part
		cframes[n] = if size > 0.05
			then place(wing, hinge * CFrame.Angles(0, if wing.Left then sweep else -sweep, 0), Vector3.one * size)
			else park
	end
	return n
end

-- Hedef ----------------------------------------------------------------------------------------------
-- ground: hedefin altındaki yer, size: hedefin yarıçapı ve payı (stud).
function InsectPillarVFX.Stab(now: number, ground: Vector3, size: number)
	if #hits >= HITS then
		return
	end
	-- Tüy, bu anda Q'ya basmış en yakın oyuncunun kanadından çıkar.
	local from, near = ground + UP * 9, math.huge
	for _, cast in casts do
		local distance = (cast.Root.Position - ground).Magnitude
		if now - cast.Start < 0.3 and distance < near then
			near = distance
			local seen = CFrame.new(cast.Root.Position) * CFrame.Angles(0, cast.Yaw, 0)
			local out = if seen:PointToObjectSpace(ground).X >= 0 then 1 else -1
			from = (seen * CFrame.new(out * random:NextNumber(2, 3.6), random:NextNumber(1.8, 4.2), 1)).Position
		end
	end
	local hit: Hit = {
		Ground = ground,
		From = from,
		Bend = (from + ground) / 2 + UP * random:NextNumber(4, 6.5),
		Start = now + InsectPillarPose.Stab + FLY_TIME * 0.6 + random:NextNumber(0, SPREAD),
		Size = size,
		Struck = false,
		Spin = random:NextNumber(0, 6.28),
		Feather = {},
		Drops = {},
		Ring = takeShot("Ring", LILAC, true),
		Puddle = takeShot("Puddle", VENOM, true),
	}
	for _, shot in { takeShot("Feather", INK, false), takeShot("FeatherGlow", LILAC, true) } do
		table.insert(hit.Feather, shot)
	end
	for k = 1, DROPS do
		local shot = takeShot("Drop", if k % 2 == 0 then LILAC else VENOM, true)
		if shot then
			local angle = 2 * math.pi * k / DROPS + hit.Spin
			table.insert(hit.Drops, {
				Shot = shot,
				Way = Vector3.new(math.cos(angle), random:NextNumber(0.6, 1.3), math.sin(angle)).Unit,
				Length = random:NextNumber(0.8, 1.4),
			})
		end
	end
	table.insert(hits, hit)
end

local function release(index: number)
	local hit = hits[index]
	giveAll(hit.Feather)
	giveShot(hit.Ring)
	giveShot(hit.Puddle)
	for _, drop in hit.Drops do
		giveShot(drop.Shot)
	end
	hits[index] = hits[#hits]
	hits[#hits] = nil
end

local function renderHit(
	hit: Hit,
	now: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local age = now - hit.Start
	if age >= 0 and not hit.Struck then
		hit.Struck = true
		venom(hit.Ground + UP, SMOKE, SPARKS)
		SoulVfxKit.Shake(hit.Ground, SHAKE_HIT, SHAKE_RANGE)
	end

	-- Tüy kavis çizer (ucu önde), saplanınca titrer, sonra incelip söner.
	local flight = math.clamp((age + FLY_TIME) / FLY_TIME, 0, 1)
	local fade = 1 - math.clamp((age - STICK_TIME + 0.15) / 0.15, 0, 1)
	local shown = age > -FLY_TIME and fade > 0.03
	local first, second = hit.From:Lerp(hit.Bend, flight), hit.Bend:Lerp(hit.Ground, flight)
	local way = second - first
	local shiver = if age > 0 then 0.12 * math.exp(-age * 9) * math.sin(age * 70) else 0
	local long = FEATHER_LONG * (0.6 + 0.4 * flight)
	local facing = Vector3.new(math.sin(hit.Spin), 0.2, math.cos(hit.Spin))
	local quill = aim(first:Lerp(second, flight), way, facing)
		* CFrame.Angles(shiver, 0, shiver)
		* CFrame.new(0, 0.25 - long, 0)
	for _, shot in hit.Feather do
		n += 1
		parts[n] = shot.Part
		cframes[n] = if shown then place(shot, quill, Vector3.new(long * 0.85 * fade, long, long * fade)) else park
	end

	local puddle = hit.Puddle
	if puddle then
		n += 1
		parts[n] = puddle.Part
		if age <= 0 or age >= PUDDLE_TIME then
			cframes[n] = park
		else
			local old = math.clamp((age - 0.5) / (PUDDLE_TIME - 0.5), 0, 1)
			local wide = hit.Size * PUDDLE_SIZE * ease(age / 0.3, 2.5) * (1 - 0.4 * old)
			puddle.Part.Transparency = 0.35 + 0.65 * old
			cframes[n] = place(
				puddle,
				CFrame.new(hit.Ground + UP * 0.03) * CFrame.Angles(0, hit.Spin, 0),
				Vector3.new(wide, 1.6, wide)
			)
		end
	end

	local ring = hit.Ring
	if ring then
		local share = age / RING_TIME
		n += 1
		parts[n] = ring.Part
		if share <= 0 or share >= 1 then
			cframes[n] = park
		else
			local wide = hit.Size * RING_SIZE * ease(share, 2.5)
			ring.Part.Transparency = share * share
			cframes[n] = place(ring, CFrame.new(hit.Ground + UP * 0.25), Vector3.new(wide, 14 * (1 - share), wide))
		end
	end

	local splash = age / DROP_TIME
	for _, each in hit.Drops do
		n += 1
		parts[n] = each.Shot.Part
		if splash <= 0 or splash >= 1 then
			cframes[n] = park
			continue
		end
		-- Damla yay çizer, sivri ucu geride kalır.
		local at = hit.Ground
			+ UP * 0.6
			+ each.Way * hit.Size * (0.4 + 2.2 * ease(splash, 1.6))
			- UP * 4 * splash * splash
		local flown = each.Way - UP * 2.2 * splash
		cframes[n] = place(each.Shot, aim(at, -flown, each.Way), Vector3.one * each.Length * (1 - 0.6 * splash))
	end
	return n
end

-- Parçaları ve yerlerini listelere ekler, yeni uzunluğu döner. park: görünmeyen parçanın yeri.
function InsectPillarVFX.Render(now: number, parts: { BasePart }, cframes: { CFrame }, n: number, park: CFrame): number
	clock = now
	for index = #casts, 1, -1 do
		local cast = casts[index]
		local humanoid = cast.Character:FindFirstChildOfClass("Humanoid")
		local dead = humanoid ~= nil and humanoid.Health <= 0
		if cast.Root.Parent == nil or dead or now - cast.Start >= CAST_TIME then
			finish(index)
		else
			n = renderCast(cast, now, parts, cframes, n, park)
		end
	end
	for index = #hits, 1, -1 do
		local hit = hits[index]
		if now - hit.Start >= PUDDLE_TIME then
			release(index)
		else
			n = renderHit(hit, now, parts, cframes, n, park)
		end
	end
	return n
end

local function newEmitter(name: string): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Enabled = false
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Drag = 3
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.Parent = venomAnchor
	return emitter
end

local function fill(pool: Pool, kind: SoulMesh.Kind, source: MeshPart, count: number, parent: Instance, park: CFrame)
	local list: { BasePart } = {}
	for _ = 1, count do
		local part = source:Clone()
		part.Name = kind
		part.CFrame = park
		part.Parent = parent
		table.insert(list, part)
	end
	pool[kind] = list
end

function InsectPillarVFX.Init(parent: Instance, park: CFrame)
	SoulVfxKit.FillProps(needles, "InsectNeedle", CASTERS, parent, park)
	venomAnchor = Instance.new("Part")
	venomAnchor.Name = "Emitter"
	venomAnchor.Size = Vector3.one
	venomAnchor.Transparency = 1
	venomAnchor.Anchored = true
	venomAnchor.CFrame = park
	ModelTemplate.QuietPart(venomAnchor)
	venomAnchor.Parent = parent
	smoke = newEmitter("Smoke")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(VENOM, INK)
	smoke.LightEmission = 0.2
	smoke.Size = NumberSequence.new(1.4, 3.8)
	smoke.Transparency = NumberSequence.new(0.45, 1)
	smoke.Lifetime = NumberRange.new(0.5, 1)
	smoke.Speed = NumberRange.new(2, 6)
	smoke.RotSpeed = NumberRange.new(-60, 60)
	sparks = newEmitter("Sparks")
	sparks.Color = ColorSequence.new(PALE, VENOM)
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new(0.6, 0)
	sparks.Lifetime = NumberRange.new(0.3, 0.7)
	sparks.Speed = NumberRange.new(8, 22)
	-- Mesh kurulumu bekler; o sırada açılış durmaz.
	task.spawn(function()
		local built, leftBuilt = SoulMesh.Build()
		if built == nil or leftBuilt == nil then
			return
		end
		for kind, count in SHOTS do
			fill(shots, kind, built[kind].Part, count, parent, park)
		end
		for _, layer in WINGS do
			fill(shots, layer.Kind, built[layer.Kind].Part, CASTERS, parent, park)
			fill(leftShots, layer.Kind, leftBuilt[layer.Kind].Part, CASTERS, parent, park)
		end
		meshes, leftMeshes = built, leftBuilt
	end)
	RunService.PreSimulation:Connect(applyPoses)
end

return InsectPillarVFX
