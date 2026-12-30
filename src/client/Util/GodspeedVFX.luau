--!strict
-- Godspeed Assassin'in görselleri (sadece istemci, hasar yok):
--   * Cast ("GodspeedCast", Q'da bir kez, oyuncuya bağlı; Direction = ilk hedefe, Radius = uzaklığı): iki elde şimşek
--     pençesi (assets/SoulWeapons/StormClaw), öne fırlatma hareketi; üç pençeden çatallanan şimşek ilk hedefte birleşir.
--   * Chain ("GodspeedChain", çizgi: bir hedeften sıradakine): zincirin halkaları sırayla atlar.
--   * Rush ("GodspeedRush", ultide bir kez, oyuncuya bağlı): gökten yıldırım, sonra ulti boyunca gövdede gezen şimşekler,
--     parlayan siluet, koşarken arkada kalan ışık izi.
--   * Spark ("GodspeedSpark"): çarpılan düşman; ultideki oyuncu yakınsa elinden şimşek uzanır.
-- Şimşekler Util/SoulMesh'in Bolt şekilleridir: parlak öz ve çevresinde saydam hâle. Parçaların yerini ProjectileRenderer'ın kare döngüsü taşır (Render).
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
type Crawl = { Bolt: Bolt, From: BasePart, FromAt: Vector3, To: BasePart, ToAt: Vector3, Until: number }
-- Işık izi: uzva takılı, koşunca arkada kalan şerit.
type Ribbon = { Anchor: BasePart, Trail: Trail }
type Wake = { Hands: { Ribbon }, Body: Ribbon?, Lamp: BasePart?, Glow: Highlight }
type Cast = {
	UserId: number,
	Character: Model,
	Root: BasePart,
	Joints: SkillPose.Joints,
	Lower: number, -- bacakların poz ağırlığı (yürürken 0)
	Run: number, -- koşma payı
	Claws: { SoulVfxKit.Prop },
	Hands: { BasePart }, -- sağ, sol
	Grip: CFrame,
	Limbs: { BasePart },
	Skill: { Start: number, Yaw: number, Target: Vector3, Thrown: boolean, Hops: number, Tip: Vector3 }?,
	Rush: { Start: number, Until: number, Struck: boolean, Crawls: { Crawl }, Wake: Wake?, Taken: boolean }?,
}

local WHITE, CYAN, BLUE = Color3.fromRGB(236, 252, 255), Color3.fromRGB(74, 196, 255), Color3.fromRGB(66, 110, 255)
local CORES: { SoulMesh.Kind } = { "BoltA", "BoltB", "BoltC" }
local GLOWS: { SoulMesh.Kind } = { "BoltAGlow", "BoltBGlow", "BoltCGlow" }
local UP = Vector3.yAxis

local CASTERS, RUSHES = 4, 4 -- aynı anda pençeyle, ultide çizilen oyuncu
local BOLTS = 40 -- her Bolt şeklinden
local FOOT = Vector3.new(0, 2.9, 0) -- kökün yerden yüksekliği
local R6_HAND = CFrame.new(0, -1.02, 0)
local JITTER = 0.045 -- sn; şimşek bu aralıkla başka biçime atlar
local FORK, FORK_WIDE = 3, 1.9 -- pençelerden çıkan şimşek: adet, genişlik (stud)
local HOP_EVERY, HOP_GROW, HOP_TIME, HOP_WIDE = 0.045, 0.04, 0.34, 3 -- zincir: halkaların arası, uzama, ömür (sn), genişlik
local HIT_HEIGHT = 1.6 -- stud; düşmanda çarptığı yükseklik
local HIT_BOLTS, HIT_TIME = 2, 0.2 -- çarpınca yere saçılan şimşek
local RING_TIME = 0.3 -- sn
local SKY, SKY_HEIGHT, SKY_TIME = 3, 38, 0.4 -- ulti yıldırımı
local CRAWLS, CRAWL_TIME, CRAWL_WIDE = 11, { 0.07, 0.16 }, 1.7 -- gövdede gezenler: adet, ömür (sn), genişlik
local ZAP_REACH = 13 -- stud; ultideki oyuncunun elinden uzanan şimşeğin boyu
local FADE_TIME = 0.4 -- sn; ulti bitince ışığın sönmesi
local SHAKE_THROW, SHAKE_RUSH, SHAKE_RANGE = 0.3, 0.7, 55 -- stud
local WALKING, LEG_BLEND, RUN_BLEND = 1.5, 12, 9 -- stud/sn, 1/sn, 1/sn

local GodspeedVFX = {}

local claws: { SoulVfxKit.Prop } = {}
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
local function takeBolt(glow: Color3): Bolt?
	local first = random:NextInteger(1, #CORES)
	for k = 0, #CORES - 1 do
		local index = (first + k - 1) % #CORES + 1
		local core = SoulMesh.Take(CORES[index], WHITE, true)
		if core then
			return {
				Core = core,
				Glow = SoulMesh.Take(GLOWS[index], glow, true),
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

local function addArc(from: Vector3, to: Vector3, start: number, time: number, grow: number, wide: number, glow: Color3)
	local bolt = takeBolt(glow)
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
		Claws = {},
		Hands = {},
		Grip = CFrame.identity,
		Limbs = {},
		Skill = nil,
		Rush = nil,
	}
	local scale = math.clamp(root.Size.Y / 2, 0.7, 1.5)
	for _, name in { "RightHand", "LeftHand" } do
		local hand = character:FindFirstChild(name)
		if hand and hand:IsA("BasePart") then
			table.insert(cast.Hands, hand)
		end
	end
	if #cast.Hands == 0 then
		scale, cast.Grip = 1, R6_HAND
		for _, name in { "Right Arm", "Left Arm" } do
			local arm = character:FindFirstChild(name)
			if arm and arm:IsA("BasePart") then
				table.insert(cast.Hands, arm)
			end
		end
	end
	for _ in cast.Hands do
		local claw = SoulVfxKit.TakeProp(claws, scale)
		if claw then
			table.insert(cast.Claws, claw)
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

local function endRush(cast: Cast)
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
		if wake.Lamp then
			(wake.Lamp:FindFirstChildOfClass("PointLight") :: PointLight).Enabled = false
			SoulVfxKit.Park(wake.Lamp)
		end
		table.insert(wakes, wake)
	end
	cast.Rush = nil
end

local function finish(index: number)
	local cast = casts[index]
	endRush(cast)
	SkillPose.Restore(cast.Joints)
	for _, claw in cast.Claws do
		SoulVfxKit.GiveProp(claws, claw)
	end
	table.remove(casts, index)
end

-- Pençenin ucu.
local function tipOf(cast: Cast, side: number): Vector3
	local hand = cast.Hands[side] or cast.Hands[1]
	return if hand then (hand.CFrame * cast.Grip * CFrame.new(0, -1.5, -0.5)).Position else cast.Root.Position
end

-- Q -------------------------------------------------------------------------------------------------
function GodspeedVFX.Cast(now: number, userId: number, root: BasePart, yaw: number, distance: number)
	local cast = castOf(userId, root)
	if cast then
		local target = root.Position - FOOT + CFrame.Angles(0, yaw, 0).LookVector * distance + UP * HIT_HEIGHT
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
	local hand = cast.Hands[1]
	if skill == nil or hand == nil then
		return
	end
	local palm = tipOf(cast, 1)
	local way = skill.Target - palm
	local side = if way.Magnitude > 0.1 then UP:Cross(way.Unit) * 1.3 else Vector3.zero
	for k = 1, FORK do
		-- Üç pençe ucundan ayrı çıkar, hedefi iki yanından ve ortasından yakalar.
		local claw = (hand.CFrame * cast.Grip * CFrame.new((k - 2) * 0.45, -1.8, -0.4)).Position
		addArc(claw, skill.Target + side * (2 - k), now, HOP_TIME, HOP_GROW, FORK_WIDE, if k == 2 then CYAN else BLUE)
	end
	table.insert(hits, { At = skill.Target - UP * HIT_HEIGHT, Time = now + HOP_GROW, Size = 1.3 })
	spark(palm, 16)
	SoulVfxKit.Flash(now, palm, 0.9)
	SoulVfxKit.Shake(cast.Root.Position, SHAKE_THROW, SHAKE_RANGE)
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
			Crawls = {},
			Wake = table.remove(wakes),
			Taken = false,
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
		addArc(tipOf(best, side), at + UP * HIT_HEIGHT, now, 0.24, 0.03, 2, CYAN)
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
		for _ = 1, if #cast.Limbs > 0 then CRAWLS else 0 do
			local bolt = takeBolt(CYAN)
			if bolt then
				local limb = cast.Limbs[1]
				local crawl: Crawl =
					{ Bolt = bolt, From = limb, FromAt = Vector3.zero, To = limb, ToAt = Vector3.zero, Until = 0 }
				table.insert(rush.Crawls, crawl)
			end
		end
	end
	local fade = math.clamp((rush.Until - now) / FADE_TIME, 0, 1)
	for k, crawl in rush.Crawls do
		if now >= crawl.Until then
			reach(crawl, cast.Limbs, now)
		end
		local from, to = crawl.From.CFrame * crawl.FromAt, crawl.To.CFrame * crawl.ToAt
		if k <= 2 then
			-- İkisi ayaklardan yere sıçrar.
			to = Vector3.new(to.X + crawl.ToAt.X * 4, ground.Y + 0.1, to.Z + crawl.ToAt.Z * 5)
		end
		n = drawBolt(crawl.Bolt, from, to, CRAWL_WIDE, 1 - fade, now, parts, cframes, n, park)
	end
	local wake = rush.Wake
	if wake and rush.Struck then
		local glow = wake.Glow
		glow.FillTransparency = 1 - 0.38 * fade
		glow.OutlineTransparency = 1 - 0.95 * fade
		for k, ribbon in wake.Hands do
			n += 1
			parts[n], cframes[n] = ribbon.Anchor, CFrame.new(tipOf(cast, k))
		end
		if wake.Body then
			n += 1
			parts[n], cframes[n] = wake.Body.Anchor, CFrame.new(cast.Root.Position)
		end
		if wake.Lamp then
			n += 1
			parts[n], cframes[n] = wake.Lamp, CFrame.new(cast.Root.Position)
		end
		if not rush.Taken then
			rush.Taken = true
			glow.Adornee, glow.Enabled = cast.Character, true
			if wake.Lamp then
				(wake.Lamp:FindFirstChildOfClass("PointLight") :: PointLight).Enabled = true
			end
		elseif age > GodspeedPose.Strike + 0.1 then
			-- İz, parça oyuncuya ışınlandıktan sonra açılır; park yerinden çizgi çekmez.
			local on = fade > 0.5
			for _, ribbon in wake.Hands do
				ribbon.Trail.Enabled = on
			end
			if wake.Body then
				wake.Body.Trail.Enabled = on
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
		for k, claw in cast.Claws do
			n += 1
			parts[n], cframes[n] = claw.Root, cast.Hands[k].CFrame * cast.Grip
		end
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
	trail.Transparency = NumberSequence.new(clear, 1)
	trail.WidthScale = NumberSequence.new(1, 0.25)
	trail.Lifetime = time
	trail.MinLength = 0.2
	trail.LightEmission = 1
	trail.LightInfluence = 0
	trail.FaceCamera = false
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
	SoulVfxKit.FillProps(claws, "StormClaw", CASTERS * 2, parent, park)
	for _ = 1, 8 do
		table.insert(sparks, newSparks(parent, park))
	end
	for _ = 1, RUSHES do
		local lamp = newAnchor("GodspeedLamp", parent, park)
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = CYAN, 16, 2.2
		light.Shadows, light.Enabled = false, false
		light.Parent = lamp
		local glow = Instance.new("Highlight")
		glow.Name = "GodspeedGlow"
		glow.FillColor, glow.OutlineColor = CYAN, WHITE
		glow.DepthMode = Enum.HighlightDepthMode.Occluded
		glow.Enabled = false
		glow.Parent = parent
		table.insert(wakes, {
			Hands = {
				newRibbon("GodspeedHandTrail", 0.35, 0.32, 0.1, parent, park),
				newRibbon("GodspeedHandTrail", 0.35, 0.32, 0.1, parent, park),
			},
			Body = newRibbon("GodspeedBodyTrail", 1.9, 0.26, 0.55, parent, park),
			Lamp = lamp,
			Glow = glow,
		})
	end
	for k, kind in CORES do
		SoulMesh.Reserve(kind, BOLTS)
		SoulMesh.Reserve(GLOWS[k], BOLTS)
	end
	SoulMesh.Reserve("Ring", 24)
	RunService.PreSimulation:Connect(applyPoses)
end

return GodspeedVFX
