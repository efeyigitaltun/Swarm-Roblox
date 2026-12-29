--!strict
-- Insect Pillar'ın Q görselleri (sadece istemci, hasar yok):
--   * Cast ("InsectCast", Q'da bir kez, oyuncuya bağlı; Direction = en yakın hedef): karakter Util/InsectPillarPose
--     hareketini oynar. Elinde iğne gibi ince kılıç (assets/SoulWeapons/InsectNeedle), sırtında açılıp kapanan kelebek
--     kanatları (InsectWing) belirir; kılıcın ucundan ince izler fırlar.
--   * Stab ("ButterflyStab", hedef başına bir kez; Direction = saplayanın yönü, Radius = hedefin boyu): ince bir iz hedefi
--     delip geçer, üstünden kanat çırpan bir kelebek ile küçükleri havalanır, zehir damlaları ve bulutu dağılır.
-- Parçalar Util/SoulVfxKit havuzundan gelir; yerlerini ProjectileRenderer'ın kare döngüsü taşır (Render).
local RunService = game:GetService("RunService")

local InsectPillarPose = require(script.Parent.InsectPillarPose)
local SkillPose = require(script.Parent.SkillPose)
local SoulVfxKit = require(script.Parent.SoulVfxKit)

type Cast = {
	UserId: number,
	Character: Model,
	Root: BasePart,
	Start: number,
	Yaw: number, -- hedefin yönü
	Joints: SkillPose.Joints,
	Lower: number, -- bacakların poz ağırlığı (yürürken 0)
	Needle: SoulVfxKit.Prop?,
	Hand: BasePart?,
	Grip: CFrame,
	Wings: { SoulVfxKit.Prop }, -- sağ, sol
	Lances: { BasePart },
}
type Moth = { Wings: { BasePart }, From: Vector3, Drift: Vector3, Size: number, Phase: number }
type Drop = { Part: BasePart, Way: Vector3, Length: number }
type Stab = {
	At: Vector3, -- hedefin gövdesi
	Start: number, -- saplama anı
	Yaw: number,
	Size: number,
	Pierced: boolean,
	Line: { BasePart }, -- dış, iç
	Wings: { SoulVfxKit.Prop },
	Body: BasePart?,
	Phase: number,
	Moths: { Moth },
	Drops: { Drop },
	Cloud: { BasePart },
}

local WHITE, LILAC = Color3.fromRGB(248, 240, 255), Color3.fromRGB(206, 150, 255)
local VIOLET, PLUM = Color3.fromRGB(142, 72, 214), Color3.fromRGB(78, 40, 120)
local DARK = Color3.fromRGB(38, 24, 52)

local CASTERS, BUTTERFLIES = 4, 16 -- aynı anda kılıçla çizilen oyuncu, hedeflerdeki büyük kelebek
local GRIP = CFrame.Angles(math.pi, 0, 0) -- kılıç kolun uzantısında
local R6_HAND = CFrame.new(0, -1.02, 0)
local FOOT = Vector3.new(0, 2.9, 0) -- kökün yerden yüksekliği
local BACK = CFrame.new(0, 0.9, 0.75) -- kanatların köke göre yeri
local BACK_SCALE, BACK_TIME = 1.7, 0.42 -- kanat boyu; açılıp kapanma süresi (sn)
local LANCES, LANCE_TIME = 5, 0.16 -- kılıcın ucundan fırlayan izler
local LANCE_LONG, LANCE_REACH = 6, 13 -- stud
local SPREAD = 0.06 -- sn; hedeflerdeki saplamalar bu aralıkta art arda gelir
local LINE_TIME, LINE_BEFORE, LINE_AFTER = 0.16, 7, 3.5 -- sn, stud: hedefi delen iz
local FLY_TIME, FLY_RISE = 0.85, 4.2 -- sn, stud: kelebeğin ömrü ve yükselmesi
local FLAP, FLAP_ANGLE = 26, 1.05 -- rad/sn, rad
local TILT = math.rad(-42) -- kelebek kameraya doğru yatar
local MOTHS, MOTH_TIME = 2, 0.7
local DROPS, DROP_TIME = 4, 0.28
local CLOUD, CLOUD_TIME, CLOUD_CLEAR = 3, 0.6, 0.45
local SHAKE, SHAKE_RANGE = 0.16, 40
local WALKING, LEG_BLEND = 1.5, 12 -- stud/sn, 1/sn

local InsectPillarVFX = {}

local needles: { SoulVfxKit.Prop } = {}
local backWings: { SoulVfxKit.Prop } = {}
local wings: { SoulVfxKit.Prop } = {}
local casts: { Cast } = {}
local stabs: { Stab } = {}
local clock = 0
local pose: { [string]: CFrame } = {}
local random = Random.new()
local ease = SoulVfxKit.EaseOut

-- Kanat çifti: menteşe frame'in ekseninde (+Y baş yönü); angle: 0 düz, pi/2 kapalı.
local function wingFrame(frame: CFrame, index: number, angle: number): CFrame
	return if index == 1 then frame * CFrame.Angles(0, -angle, 0) else frame * CFrame.Angles(0, angle + math.pi, 0)
end

-- Oyuncu --------------------------------------------------------------------------------------------
local function finish(index: number)
	local cast = casts[index]
	SkillPose.Restore(cast.Joints)
	if cast.Needle then
		SoulVfxKit.GiveProp(needles, cast.Needle)
	end
	for _, wing in cast.Wings do
		SoulVfxKit.GiveProp(backWings, wing)
	end
	SoulVfxKit.GiveBlocks(cast.Lances)
	table.remove(casts, index)
end

function InsectPillarVFX.Cast(now: number, userId: number, root: BasePart, yaw: number)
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
		Start = now,
		Yaw = yaw,
		Joints = SkillPose.JointsOf(character),
		Lower = 1,
		Needle = nil,
		Hand = nil,
		Grip = GRIP,
		Wings = {},
		Lances = SoulVfxKit.TakeBlocks(LANCES, LILAC, true),
	}
	local hand, arm = character:FindFirstChild("RightHand"), character:FindFirstChild("Right Arm")
	if hand and hand:IsA("BasePart") then
		cast.Hand = hand
		cast.Needle = SoulVfxKit.TakeProp(needles, math.clamp(root.Size.Y / 2, 0.7, 1.5))
	elseif arm and arm:IsA("BasePart") then
		cast.Hand, cast.Grip = arm, R6_HAND * GRIP
		cast.Needle = SoulVfxKit.TakeProp(needles, 1)
	end
	for _ = 1, 2 do
		local wing = SoulVfxKit.TakeProp(backWings, BACK_SCALE)
		if wing then
			table.insert(cast.Wings, wing)
		end
	end
	SoulVfxKit.Dust(root.Position - FOOT, 3)
	table.insert(casts, cast)
end

-- Eklemler fizikten hemen önce yazılır: animasyonun o karedeki pozunun üstüne gelir.
local function applyPoses(dt: number)
	for _, cast in casts do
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

local function renderCast(
	cast: Cast,
	now: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local time = now - cast.Start
	if cast.Needle and cast.Hand then
		n += 1
		parts[n], cframes[n] = cast.Needle.Root, cast.Hand.CFrame * cast.Grip
	end
	local base = CFrame.new(cast.Root.Position) * CFrame.Angles(0, cast.Yaw, 0)
	-- Sırtta önce kapalı duran, saplarken açılan kanatlar.
	local open = ease((time - 0.05) / 0.09, 2) * (1 - math.clamp((time - 0.28) / (BACK_TIME - 0.28), 0, 1) ^ 2)
	for index, wing in cast.Wings do
		n += 1
		parts[n] = wing.Root
		cframes[n] = if time < 0.04 or time >= BACK_TIME
			then park
			else wingFrame(base * BACK * CFrame.Angles(math.rad(-24), 0, 0), index, 1.45 - 1.15 * open)
	end
	-- Kılıcın ucundan öne fırlayan ince izler.
	local share = (time - InsectPillarPose.Stab + 0.02) / LANCE_TIME
	for k, lance in cast.Lances do
		n += 1
		parts[n] = lance
		if share <= 0 or share >= 1 then
			cframes[n] = park
			continue
		end
		local around = k * 2.4
		local wide = if k == 1 then 0 else 0.55
		local thick = (if k == 1 then 0.3 else 0.1) * (1 - share)
		local long = LANCE_LONG * (if k == 1 then 1.5 else 1) * (1 - 0.5 * share)
		SoulVfxKit.Fit(lance, Vector3.new(thick, thick, long))
		cframes[n] = base
			* CFrame.new(
				math.cos(around) * wide,
				0.6 + math.sin(around) * wide,
				-2 - (LANCE_REACH - (k % 3) * 2) * ease(share, 2)
			)
	end
	return n
end

-- Hedef ----------------------------------------------------------------------------------------------
-- ground: hedefin altındaki yer, yaw: saplayandan hedefe yön, size: hedefin yarıçapı ve payı (stud).
function InsectPillarVFX.Stab(now: number, ground: Vector3, size: number, yaw: number)
	local at = ground + Vector3.new(0, math.max(size, 2), 0)
	local stab: Stab = {
		At = at,
		Start = now + InsectPillarPose.Stab + random:NextNumber(0, SPREAD),
		Yaw = yaw,
		Size = size,
		Pierced = false,
		Line = {},
		Wings = {},
		Body = nil,
		Phase = random:NextNumber(0, 6.28),
		Moths = {},
		Drops = {},
		Cloud = {},
	}
	for k = 1, 2 do
		local part = SoulVfxKit.Take("Block", if k == 1 then VIOLET else WHITE, true)
		if part then
			table.insert(stab.Line, part)
		end
	end
	if #wings >= 2 then
		for _ = 1, 2 do
			table.insert(stab.Wings, SoulVfxKit.TakeProp(wings, 1) :: SoulVfxKit.Prop)
		end
		stab.Body = SoulVfxKit.Take("Block", DARK, false)
	end
	for _ = 1, MOTHS do
		local moth: Moth = {
			Wings = {},
			From = at + Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-0.5, 0.5), random:NextNumber(-1, 1)),
			Drift = Vector3.new(random:NextNumber(-3.5, 3.5), random:NextNumber(3, 6), random:NextNumber(-3.5, 3.5)),
			Size = random:NextNumber(0.7, 1),
			Phase = random:NextNumber(0, 6.28),
		}
		for _ = 1, 2 do
			local part = SoulVfxKit.Take("Spike", LILAC, true)
			if part then
				table.insert(moth.Wings, part)
			end
		end
		table.insert(stab.Moths, moth)
	end
	for k = 1, DROPS do
		local part = SoulVfxKit.Take("Spike", if k % 2 == 0 then VIOLET else LILAC, true)
		if part then
			-- Damlalar iğnenin çıktığı yöne saçılır.
			local way = CFrame.Angles(0, yaw + random:NextNumber(-0.8, 0.8), 0).LookVector
			table.insert(stab.Drops, {
				Part = part,
				Way = (way + Vector3.new(0, random:NextNumber(-0.1, 0.8), 0)).Unit,
				Length = random:NextNumber(0.9, 1.7),
			})
		end
	end
	for _ = 1, CLOUD do
		local part = SoulVfxKit.Take("Ball", PLUM, false)
		if part then
			part.Transparency = CLOUD_CLEAR
			table.insert(stab.Cloud, part)
		end
	end
	table.insert(stabs, stab)
end

local function release(index: number)
	local stab = stabs[index]
	SoulVfxKit.GiveBlocks(stab.Line)
	for _, wing in stab.Wings do
		SoulVfxKit.GiveProp(wings, wing)
	end
	if stab.Body then
		SoulVfxKit.Give("Block", stab.Body)
	end
	for _, moth in stab.Moths do
		for _, part in moth.Wings do
			SoulVfxKit.Give("Spike", part)
		end
	end
	for _, drop in stab.Drops do
		SoulVfxKit.Give("Spike", drop.Part)
	end
	for _, part in stab.Cloud do
		SoulVfxKit.Give("Ball", part)
	end
	stabs[index] = stabs[#stabs]
	stabs[#stabs] = nil
end

local function renderStab(
	stab: Stab,
	now: number,
	parts: { BasePart },
	cframes: { CFrame },
	n: number,
	park: CFrame
): number
	local age = now - stab.Start
	if age >= 0 and not stab.Pierced then
		stab.Pierced = true
		SoulVfxKit.Shake(stab.At, SHAKE, SHAKE_RANGE)
	end
	local turn = CFrame.new(stab.At) * CFrame.Angles(0, stab.Yaw, 0)

	-- İz: önden girer, arkadan çıkar.
	local head = -LINE_BEFORE + (LINE_BEFORE + LINE_AFTER + stab.Size) * ease(age / 0.05, 1)
	local tail = -LINE_BEFORE + (LINE_BEFORE + LINE_AFTER + stab.Size) * ease((age - 0.05) / (LINE_TIME - 0.05), 2)
	for k, part in stab.Line do
		n += 1
		parts[n] = part
		if age <= 0 or head - tail < 0.2 then
			cframes[n] = park
			continue
		end
		local thick = if k == 1 then 0.2 else 0.1
		SoulVfxKit.Fit(part, Vector3.new(thick, thick, (head - tail) * (if k == 1 then 0.85 else 1)))
		cframes[n] = turn * CFrame.new(0, 0, -(head + tail) / 2) * CFrame.Angles(0, 0, math.pi / 4)
	end

	-- Kelebek saplanan yerden açılır, kanat çırparak yükselir, sonda kanatlarını kapatıp kaybolur.
	local life = age / FLY_TIME
	local flying = age > 0.03 and life < 1
	local rise = FLY_RISE * ease(life, 1.6)
	local sway = math.sin(age * 5 + stab.Phase) * 0.6
	local fly = turn * CFrame.new(sway, stab.Size * 0.4 + rise, 0) * CFrame.Angles(TILT, 0, sway * 0.3)
	local flap = 0.35 + FLAP_ANGLE * (0.5 + 0.5 * math.sin(age * FLAP + stab.Phase))
	if life > 0.85 then
		flap += (1.5 - flap) * (life - 0.85) / 0.15
	end
	for index, wing in stab.Wings do
		n += 1
		parts[n] = wing.Root
		cframes[n] = if flying then wingFrame(fly, index, flap) else park
	end
	if stab.Body then
		n += 1
		parts[n] = stab.Body
		SoulVfxKit.Fit(stab.Body, Vector3.new(0.16, 1.5, 0.16))
		cframes[n] = if flying then fly else park
	end

	for _, moth in stab.Moths do
		local share = age / MOTH_TIME
		local size = moth.Size * math.clamp(share * 8, 0, 1) * (1 - math.clamp(share, 0, 1) ^ 4)
		local beat = 0.25 + 1.1 * (0.5 + 0.5 * math.sin(age * FLAP * 1.3 + moth.Phase))
		local at = moth.From
			+ moth.Drift * ease(share, 1.5)
			+ Vector3.new(math.sin(age * 9 + moth.Phase), 0, math.cos(age * 7 + moth.Phase)) * 0.5
		local frame = CFrame.new(at) * CFrame.Angles(0, moth.Phase + age * 2, 0) * CFrame.Angles(TILT, 0, 0)
		for index, part in moth.Wings do
			n += 1
			parts[n] = part
			if share <= 0 or share >= 1 or size < 0.1 then
				cframes[n] = park
				continue
			end
			SoulVfxKit.Fit(part, Vector3.new(size, size * 1.3, 0.06))
			-- Üçgenin dik köşesi menteşede.
			cframes[n] = wingFrame(frame, index, beat) * CFrame.new(size / 2, 0, 0) * CFrame.Angles(0, 0, -0.5)
		end
	end

	local splash = age / DROP_TIME
	for _, drop in stab.Drops do
		n += 1
		parts[n] = drop.Part
		if splash <= 0 or splash >= 1 then
			cframes[n] = park
			continue
		end
		local size = Vector3.new(0.26 * (1 - splash), drop.Length * (1 - 0.5 * splash), 0.26 * (1 - splash))
		SoulVfxKit.Fit(drop.Part, size)
		-- +Y'si gittiği yöne bakan dönüş.
		local out = CFrame.lookAt(Vector3.zero, drop.Way).Rotation * CFrame.Angles(-math.pi / 2, 0, 0)
		cframes[n] = SoulVfxKit.SpikeCFrame(stab.At + drop.Way * (stab.Size * 0.6 + 4 * ease(splash, 2)), out, size)
	end

	local puff = age / CLOUD_TIME
	for k, part in stab.Cloud do
		n += 1
		parts[n] = part
		if puff <= 0 or puff >= 1 then
			cframes[n] = park
			continue
		end
		local angle = k * 2.1 + stab.Phase
		local out = stab.Size * 0.5 * (0.6 + ease(puff, 2))
		SoulVfxKit.Fit(part, Vector3.one * math.max(stab.Size * (0.35 + 0.3 * puff) * (1 - puff ^ 3), 0.05))
		cframes[n] = CFrame.new(
			stab.At + Vector3.new(math.cos(angle) * out, 1.2 * puff - stab.Size * 0.4, math.sin(angle) * out)
		)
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
		if cast.Root.Parent == nil or dead or InsectPillarPose.IsOver(now - cast.Start) then
			finish(index)
		else
			n = renderCast(cast, now, parts, cframes, n, park)
		end
	end
	for index = #stabs, 1, -1 do
		local stab = stabs[index]
		if now - stab.Start >= FLY_TIME then
			release(index)
		else
			n = renderStab(stab, now, parts, cframes, n, park)
		end
	end
	return n
end

function InsectPillarVFX.Init(parent: Instance, park: CFrame)
	SoulVfxKit.FillProps(needles, "InsectNeedle", CASTERS, parent, park)
	SoulVfxKit.FillProps(backWings, "InsectWing", CASTERS * 2, parent, park)
	SoulVfxKit.FillProps(wings, "InsectWing", BUTTERFLIES * 2, parent, park)
	RunService.PreSimulation:Connect(applyPoses)
end

return InsectPillarVFX
