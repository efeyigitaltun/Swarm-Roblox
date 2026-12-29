--!strict
-- Envanter penceresindeki 3D sahne (Ekipman ve Soul tarafı ortak): oyuncunun kendi karakterinin kopyası bir kaidenin
-- üstünde, pencerenin içindeki bir ViewportFrame'de durur. Oyunun kamerasına ve kontrollerine dokunmaz.
--   * Open(host): sahne host'un içine kurulur. Close: silinir.
--   * Travel: sekme değişirken sahne silinmez, sıradaki Open'da eski yerinden yenisine süzülür (Util/TabSlide).
--   * Uçan animasyonlu karakter sunağa indirilir; boy, animasyonlu pozda ölçülür.
--   * Oyuncunun attığı Roblox emote'unu kopya da oynar (Util/EmoteMirror); yutma ve seviye atlama önceliklidir.
--   * SetLook: kuşanılan item'lar kopyada görünür (Shared/ItemLook).
--   * SetAura: kuşanılan Soul'un nadirlik rengi karakterin arkasında ve zemindeki ışıklarda parlar.
--   * LevelUp: Soul yükselince karakter kollarını kaldırır, ışık ve kıvılcım saçılır.
--   * Swallow: uçan Soul ikonu ele gelir, el ağza gider, Soul yutulur, karakter parıldar.
-- Eklemler elle (Transform, animasyonun üstüne) hareket eder: R6'da Motor6D, R15'te AnimationConstraint. Animasyon
-- asset'i gerekmez. Eklem bulunamazsa (alışılmadık avatar) Soul doğrudan ağza uçar.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ItemLook = require(ReplicatedStorage.Shared.ItemLook)
local SETTINGS = require(ReplicatedStorage.Shared.Config.SoulScreen)
local CharacterCopy = require(script.Parent.CharacterCopy)
local EmoteMirror = require(script.Parent.EmoteMirror)

local STAGE = SETTINGS.Stage
local MIN_HEIGHT, MAX_HEIGHT = 5, 8.5 -- stud; kadraj karakterin boyuna göre, bu sınırlar içinde
local HAIR = 0.35 -- stud; kafanın üstünde saça bırakılan pay
local OVERSCAN = 1.5 -- görüntü yerinden bu kat büyük çizilir: kanat, şapka ve uzun saç kenarda kesilmesin
-- Uçan bekleme animasyonları: ayakların en alçak anı sunağa değecek kadar karakter indirilir.
local SETTLE_TIME = 1 -- sn; açılışta boy ve yükseklik bu sürede oturur, boy sonra değişmez
local SETTLE_RATE, SINK_RATE = 8, 0.4 -- 1/sn; açılışta (ve ayak zemine girince) hızlı, sonra yavaş
local MAX_DROP = 5 -- stud
local MIN_WIDTH = 6.4 -- stud; kaide dar panelde kesilmesin
local TILT = math.rad(8) -- kamera hafif yukarıdan bakar
local FULL_TURN = math.pi * 2
local AMBIENT, LIGHT = Color3.fromRGB(190, 184, 214), Color3.fromRGB(255, 247, 235)
local TRAVEL_HOLD = 0.5 -- sn; Travel'dan sonra yeni yer bu kadar beklenir, açılmazsa sahne kapanır
local SPARKS = 14 -- yutunca ve seviye atlayınca saçılan kıvılcım

-- Zemin: altın kenarlı, sekizgen taş sunak; halkası, işaretleri, yan ışıkları ve kristalleri Soul'un renginde yanar.
local GOLD, GOLD_DARK = Color3.fromRGB(240, 180, 64), Color3.fromRGB(201, 138, 38)
local STONE_TOP, STONE_SIDE = Color3.fromRGB(43, 33, 80), Color3.fromRGB(58, 45, 109)
local STONE_STEP, STONE_BASE = Color3.fromRGB(50, 38, 92), Color3.fromRGB(36, 26, 71)
local NO_SOUL = Color3.fromRGB(168, 134, 255) -- Soul kuşanılmamışken ışığın rengi
local MARKS, SIDES = 16, 8 -- üstteki işaretler, sekizgenin kenarları
local CRYSTAL = Vector2.new(0.19, 0.36) -- kristalin yarı eni ve yarı boyu
local CRYSTAL_BOB, CRYSTAL_TIME = 0.07, 3 -- süzülme: stud, sn

type Joint = {
	Motor: Motor6D | AnimationConstraint,
	Rest: CFrame, -- eklemin bağlı olduğu parçadaki dönüşü
	Offset: CFrame?, -- animasyonun üstüne eklenen poz
	Base: CFrame, -- animasyonun son verdiği poz
	Written: CFrame?, -- bizim son yazdığımız (animasyon durduysa üst üste binmesin)
}
type Pose = { Pitch: number, Yaw: number, Roll: number }
type LevelUp = { Color: Color3, Start: number }
type Travel = { Position: Vector2, Size: Vector2, Start: number, Time: number, Moved: boolean } -- eski yer (piksel)
type Swallow = {
	Icon: GuiObject,
	From: Vector2, -- ikonun ekranında (piksel)
	Size: number, -- ikonun başlangıç boyu (piksel)
	Color: Color3,
	Start: number,
	Done: () -> (),
}

local SoulStage = {}

local localPlayer = Players.LocalPlayer :: Player
local host: GuiObject? = nil -- sahnenin içinde durduğu parça; nil = kapalı
local mover: Frame? = nil -- host'un içinde sahnenin tamamı; süzülürken yeri ve boyu değişir
local viewport: ViewportFrame? = nil
local camera: Camera? = nil
local clone: Model? = nil
local cloneHead: BasePart? = nil
local cloneHand: BasePart? = nil
local joints: { [string]: Joint } = {}
local connections: { RBXScriptConnection } = {}
local height = 6
local copy: CharacterCopy.Copy? = nil
local feet: { BasePart } = {}
local emote: EmoteMirror.Mirror? = nil
local drop = 0 -- karakterin indirildiği miktar (stud)
local settleUntil, lastStep = 0, 0
local lifted = false -- emote yüzünden indirme payı kaldırıldı
local objects: { Instance } = {} -- kapanınca silinenler
local aura: ImageLabel? = nil
local auraColor: Color3? = nil
local rays: ImageLabel? = nil
local burst: ImageLabel? = nil
local sparks: { ImageLabel } = {}
local swallow: Swallow? = nil
local levelUp: LevelUp? = nil
local travel: Travel? = nil
-- Zeminin Soul renginde yanan parçaları. Mix: karıştığı renk, Share: ne kadar.
local lights: { { Part: BasePart, Mix: Color3, Share: number } } = {}
local crystals: { { Part: BasePart, Rest: CFrame, Phase: number } } = {}

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- a..b arasında 0'dan 1'e yumuşak geçiş.
local function ramp(t: number, a: number, b: number): number
	return smooth((t - a) / (b - a))
end

local function findJoint(model: Model, names: { string }): Joint?
	for _, object in model:GetDescendants() do
		if table.find(names, object.Name) == nil then
			continue
		end
		if object:IsA("Motor6D") then
			return { Motor = object, Rest = object.C0.Rotation, Base = object.Transform }
		elseif object:IsA("AnimationConstraint") and object.Attachment0 then
			return { Motor = object, Rest = object.Attachment0.CFrame.Rotation, Base = object.Transform }
		end
	end
	return nil
end

local JOINT_NAMES: { [string]: { string } } = {
	RightShoulder = { "RightShoulder", "Right Shoulder" },
	LeftShoulder = { "LeftShoulder", "Left Shoulder" },
	RightElbow = { "RightElbow" },
	LeftElbow = { "LeftElbow" },
	Neck = { "Neck" },
}

-- Eklemi bağlı olduğu parçanın eksenlerinde çevirir: +Pitch öne/yukarı kaldırır, +Yaw sola döndürür.
local function bend(name: string, pose: Pose)
	local joint = joints[name]
	if joint == nil then
		return
	end
	local turn = CFrame.Angles(0, 0, pose.Roll) * CFrame.Angles(0, pose.Yaw, 0) * CFrame.Angles(pose.Pitch, 0, 0)
	joint.Offset = joint.Rest:Inverse() * turn * joint.Rest
end

-- Animasyondan sonra, fizikten önce (PreSimulation) pozları eklemlere yazar.
local function applyPose()
	for _, joint in joints do
		local motor = joint.Motor
		local offset = joint.Offset
		if offset == nil then
			continue
		end
		if motor.Transform ~= joint.Written then
			joint.Base = motor.Transform
		end
		motor.Transform = offset * joint.Base
		joint.Written = motor.Transform
	end
end

local function stepPose(delta: number)
	applyPose()
	if emote then
		EmoteMirror.step(emote, delta, swallow ~= nil or levelUp ~= nil)
	end
end

local function restPose()
	for _, joint in joints do
		if joint.Offset then
			joint.Motor.Transform = joint.Base
		end
		joint.Offset, joint.Written = nil, nil
	end
end

local function setJaw(open: number)
	local head = cloneHead
	local face = head and head:FindFirstChildOfClass("FaceControls")
	if face then
		face.JawDrop = open
	end
end

local function buildClone(world: WorldModel): Model?
	local made = CharacterCopy.new(localPlayer, world)
	copy = made
	if made == nil then
		return nil
	end
	-- Kopya kameraya bakar (kamera sahnenin +Z tarafında; karakterin önü -Z).
	drop = 0
	made:Place(CFrame.Angles(0, math.pi, 0))
	table.clear(joints)
	for name, aliases in JOINT_NAMES do
		local joint = findJoint(made.Model, aliases)
		if joint then
			joints[name] = joint
		end
	end
	local head = made.Model:FindFirstChild("Head")
	cloneHead = if head and head:IsA("BasePart") then head else nil
	local hand = made.Model:FindFirstChild("RightHand") or made.Model:FindFirstChild("Right Arm")
	cloneHand = if hand and hand:IsA("BasePart") then hand else nil
	height = math.clamp(made.Model:GetExtentsSize().Y, MIN_HEIGHT, MAX_HEIGHT)
	table.clear(feet)
	for _, name in { "LeftFoot", "RightFoot", "Left Leg", "Right Leg" } do
		local foot = made.Model:FindFirstChild(name)
		if foot and foot:IsA("BasePart") then
			table.insert(feet, foot)
		end
	end
	emote = EmoteMirror.new(localPlayer, made.Model)
	lastStep = os.clock()
	settleUntil = lastStep + SETTLE_TIME
	return made.Model
end

-- Karakterin arkasında ya da önünde ışık görseli. size: host'un yüksekliğine oran.
local function glow(parent: GuiObject, name: string, image: string, size: number, layer: number): ImageLabel
	local label = Instance.new("ImageLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(size, size)
	label.SizeConstraint = Enum.SizeConstraint.RelativeYY
	label.Image = image
	label.ImageTransparency = 1
	label.ZIndex = layer
	label.Parent = parent
	table.insert(objects, label)
	return label
end

local function dress(object: BasePart, world: Instance, name: string, size: Vector3, spot: CFrame, color: Color3)
	object.Name = name
	object.Anchored = true
	object.CanCollide = false
	object.CastShadow = false
	object.Material = Enum.Material.SmoothPlastic
	object.Size = size
	object.CFrame = spot
	object.Color = color
	object.Parent = world
end

local function block(world: Instance, name: string, size: Vector3, spot: CFrame, color: Color3): Part
	local object = Instance.new("Part")
	dress(object, world, name, size, spot, color)
	return object
end

-- top: üst yüzün yüksekliği (ayaklar 0'da). width: karşılıklı iki kenarın arası.
local function octagon(world: Instance, name: string, width: number, top: number, thickness: number, color: Color3)
	local size = Vector3.new(width, thickness, width * math.tan(math.pi / 8))
	for index = 0, 3 do
		local turn = CFrame.Angles(0, math.pi / 8 + index * math.pi / 4, 0)
		block(world, name, size, CFrame.new(0, top - thickness / 2, 0) * turn, color)
	end
end

local function circle(world: Instance, name: string, diameter: number, top: number, color: Color3): Part
	local thickness = 0.05
	local spot = CFrame.new(0, top - thickness / 2, 0) * CFrame.Angles(0, 0, math.pi / 2)
	local object = block(world, name, Vector3.new(thickness, diameter, diameter), spot, color)
	object.Shape = Enum.PartType.Cylinder
	return object
end

-- Zeminin ışıkları kuşanılan Soul'un rengini alır.
local function tintFloor()
	local color = auraColor or NO_SOUL
	for _, light in lights do
		light.Part.Color = color:Lerp(light.Mix, light.Share)
	end
end

local function addLight(object: BasePart, mix: Color3?, share: number?)
	object.Material = Enum.Material.Neon
	table.insert(lights, { Part = object, Mix = mix or STONE_BASE, Share = share or 0 })
end

-- Ucu yukarı ve aşağı bakan kristal: ortada birleşen dört kama. Kameraya bakar.
local function buildCrystal(world: Instance, spot: CFrame, phase: number)
	local size = Vector3.new(0.16, CRYSTAL.Y, CRYSTAL.X)
	for _, flip in { 0, math.pi } do
		for _, side in { -1, 1 } do
			local rest = spot
				* CFrame.Angles(0, 0, flip)
				* CFrame.new(side * CRYSTAL.X / 2, CRYSTAL.Y / 2, 0)
				* CFrame.Angles(0, -side * math.pi / 2, 0)
			local wedge = Instance.new("WedgePart")
			dress(wedge, world, "Crystal", size, rest, NO_SOUL)
			addLight(wedge, Color3.new(1, 1, 1), 0.25)
			table.insert(crystals, { Part = wedge, Rest = rest, Phase = phase })
		end
	end
end

local function buildFloor(world: Instance)
	table.clear(lights)
	table.clear(crystals)
	-- Alttan üste: geniş taban, dar gövde, geniş üst taş.
	octagon(world, "Base", 5.7, -0.98, 0.26, STONE_BASE)
	octagon(world, "BaseTrim", 5.76, -0.92, 0.09, GOLD)
	octagon(world, "BaseTop", 5.4, -0.86, 0.1, STONE_STEP)
	octagon(world, "Foot", 4.9, -0.74, 0.14, STONE_SIDE)
	octagon(world, "Waist", 4.2, -0.34, 0.44, STONE_BASE)
	octagon(world, "Neck", 4.7, -0.24, 0.14, STONE_SIDE)
	octagon(world, "Slab", 5.2, -0.03, 0.24, STONE_SIDE)
	octagon(world, "SlabTrim", 5.27, -0.06, 0.1, GOLD)
	octagon(world, "Top", 4.95, 0, 0.12, STONE_TOP)
	-- İç içe diskler: üstteki alttakinin ortasını kapatır, kenarda halka kalır.
	circle(world, "GoldRing", 4.35, 0.02, GOLD)
	circle(world, "GoldFill", 4.25, 0.035, STONE_TOP)
	addLight(circle(world, "OuterRing", 3.95, 0.05, NO_SOUL))
	circle(world, "OuterFill", 3.75, 0.065, STONE_TOP)
	addLight(circle(world, "InnerRing", 2.7, 0.08, NO_SOUL), STONE_BASE, 0.4)
	circle(world, "InnerFill", 2.6, 0.095, STONE_STEP)
	-- Halkaların arasındaki işaretler: bir baklava, bir çizgi.
	for index = 1, MARKS do
		local spot = CFrame.Angles(0, (index + 0.5) * FULL_TURN / MARKS, 0) * CFrame.new(0, 0.075, 1.6)
		if index % 2 == 0 then
			local turned = spot * CFrame.Angles(0, math.pi / 4, 0)
			addLight(block(world, "Mark", Vector3.new(0.26, 0.04, 0.26), turned, NO_SOUL))
		else
			addLight(block(world, "Mark", Vector3.new(0.1, 0.04, 0.3), spot, NO_SOUL), STONE_BASE, 0.35)
		end
	end
	for index = 1, SIDES do
		-- Yan yüzde altın çerçeveli ışık, köşelerde altın parçalar.
		local face = CFrame.Angles(0, (index + 0.5) * FULL_TURN / SIDES, 0)
		block(world, "PanelFrame", Vector3.new(1.05, 0.26, 0.06), face * CFrame.new(0, -0.54, 2.1), GOLD_DARK)
		addLight(block(world, "Panel", Vector3.new(0.93, 0.18, 0.08), face * CFrame.new(0, -0.54, 2.1), NO_SOUL))
		local corner = CFrame.Angles(0, index * FULL_TURN / SIDES, 0)
		block(world, "Pillar", Vector3.new(0.24, 0.46, 0.24), corner * CFrame.new(0, -0.53, 2.26), GOLD)
		block(world, "SlabCorner", Vector3.new(0.34, 0.2, 0.2), corner * CFrame.new(0, -0.13, 2.76), GOLD)
		block(world, "BaseCorner", Vector3.new(0.3, 0.16, 0.26), corner * CFrame.new(0, -1, 3.02), GOLD)
		if index % 2 == 1 then
			local stand = corner * CFrame.new(0, 0.06, 2.3)
			block(world, "Stand", Vector3.new(0.36, 0.12, 0.36), stand * CFrame.Angles(0, math.pi / 4, 0), GOLD)
			buildCrystal(world, CFrame.new(stand.Position + Vector3.new(0, 0.49, 0)), index / SIDES)
		end
	end
	tintFloor()
end

local function stepCrystals()
	for _, crystal in crystals do
		local lift = math.sin((os.clock() / CRYSTAL_TIME + crystal.Phase) * FULL_TURN) * CRYSTAL_BOB
		crystal.Part.CFrame = crystal.Rest + Vector3.new(0, lift, 0)
	end
end

local function buildScene(place: GuiObject)
	local parent = Instance.new("Frame")
	parent.Name = "SceneFrame"
	parent.BackgroundTransparency = 1
	parent.Size = UDim2.fromScale(1, 1)
	parent.Parent = place
	mover = parent
	table.insert(objects, parent)

	local images = SETTINGS.Images
	aura = glow(parent, "Aura", images.ui_fx_flash, 1.05, 1)
	rays = glow(parent, "Rays", images.ui_fx_ray, 1.2, 1)
	burst = glow(parent, "Burst", images.ui_fx_glow, 1, 3)
	for index = 1, SPARKS do
		sparks[index] = glow(parent, "Spark", images.ui_fx_spark, 0.08, 4)
	end

	local view = Instance.new("ViewportFrame")
	view.Name = "CharacterViewport"
	view.BackgroundTransparency = 1
	view.AnchorPoint = Vector2.new(0.5, 0.5)
	view.Position = UDim2.fromScale(0.5, 0.5)
	view.Size = UDim2.fromScale(OVERSCAN, OVERSCAN)
	view.ZIndex = 2
	view.Ambient = AMBIENT
	view.LightColor = LIGHT
	view.LightDirection = Vector3.new(0.4, -0.6, -1)
	table.insert(objects, view)
	viewport = view

	-- WorldModel olmadan ViewportFrame içinde animasyon oynamaz.
	local world = Instance.new("WorldModel")
	world.Parent = view
	buildFloor(world)

	local eye = Instance.new("Camera")
	eye.FieldOfView = 2 * math.deg(math.atan(OVERSCAN * math.tan(math.rad(STAGE.FieldOfView) / 2)))
	eye.Parent = view
	view.CurrentCamera = eye
	camera = eye
	-- Animator'ın çalışması için sahne önce ekrana girmeli.
	view.Parent = parent
	clone = buildClone(world)
end

local function showAura(strength: number)
	if aura then
		aura.ImageColor3 = auraColor or Color3.new(1, 1, 1)
		aura.ImageTransparency = if auraColor then 1 - 0.75 * strength else 1
	end
end

-- Ağzın sahnedeki konumu (yüzün önünde, başın alt yarısında).
local function mouthPosition(): Vector3
	local head = cloneHead
	if head then
		return (head.CFrame * CFrame.new(0, -head.Size.Y * 0.2, -head.Size.Z * 0.55)).Position
	end
	return Vector3.new(0, height * 0.75, 0.6)
end

local function handPosition(): Vector3
	local hand = cloneHand
	if hand then
		return (hand.CFrame * CFrame.new(0, -hand.Size.Y * 0.45, 0)).Position
	end
	return mouthPosition()
end

-- Sahnedeki noktanın ekrandaki yeri (host'un ortasından hesaplanır; dikey görüş açısı FieldOfView).
local function toScreen(position: Vector3): Vector2
	local parent, eye = host, camera
	if parent == nil or eye == nil then
		return Vector2.zero
	end
	local point = eye.CFrame:PointToObjectSpace(position)
	local half = parent.AbsoluteSize.Y / 2
	local depth = math.max(-point.Z, 0.1) * math.tan(math.rad(STAGE.FieldOfView) / 2)
	return parent.AbsolutePosition
		+ parent.AbsoluteSize / 2
		+ Vector2.new(point.X / depth * half, -point.Y / depth * half)
end

local function setShine(color: Color3, shine: number)
	if rays and burst then
		rays.ImageColor3, burst.ImageColor3 = color, color
		rays.ImageTransparency = 1 - shine
		burst.ImageTransparency = 1 - 0.7 * shine
	end
	if viewport then
		viewport.Ambient = AMBIENT:Lerp(Color3.new(1, 1, 1):Lerp(color, 0.35), shine)
	end
end

-- Işınlar döner, kıvılcımlar dışarı saçılıp söner. turn: ışınların açısı; flight: kıvılcımın yolu 0..1.
local function stepSparks(color: Color3, turn: number, flight: number, tall: number)
	if rays then
		rays.Rotation = turn
	end
	for index, spark in sparks do
		local angle = index / SPARKS * FULL_TURN + index % 3 * 0.2
		local far = (0.3 + index % 4 * 0.07) * (1 - (1 - flight) ^ 2) * tall
		spark.ImageColor3 = if index % 2 == 0 then color else Color3.new(1, 1, 1)
		spark.ImageTransparency = if flight > 0 then flight else 1
		spark.Position = UDim2.new(0.5, math.cos(angle) * far, 0.45, math.sin(angle) * far)
	end
end

local function endLevelUp()
	local current = levelUp
	if current == nil then
		return
	end
	levelUp = nil
	restPose()
	setJaw(0)
	setShine(current.Color, 0)
	for _, spark in sparks do
		spark.ImageTransparency = 1
	end
end

local function stepLevelUp(current: LevelUp)
	local k = (os.clock() - current.Start) / SETTINGS.LevelUpTime
	local parent = host
	if k >= 1 or parent == nil then
		endLevelUp()
		return
	end
	local cheer = ramp(k, 0, 0.18) * (1 - ramp(k, 0.75, 1))
	bend("RightShoulder", { Pitch = math.rad(150) * cheer, Yaw = 0, Roll = math.rad(-28) * cheer })
	bend("LeftShoulder", { Pitch = math.rad(150) * cheer, Yaw = 0, Roll = math.rad(28) * cheer })
	bend("Neck", { Pitch = math.rad(10) * cheer, Yaw = 0, Roll = 0 })
	setJaw(0.55 * cheer)
	setShine(current.Color, ramp(k, 0, 0.12) * (1 - ramp(k, 0.6, 1)))
	stepSparks(current.Color, k * 90, math.clamp(k / 0.6, 0, 1), parent.AbsoluteSize.Y)
end

local function endSwallow()
	local current = swallow
	if current == nil then
		return
	end
	swallow = nil
	current.Icon.Visible = false
	restPose()
	setJaw(0)
	setShine(current.Color, 0)
	for _, spark in sparks do
		spark.ImageTransparency = 1
	end
	auraColor = current.Color
	tintFloor()
	showAura(1)
	current.Done()
end

-- Yutma zaman çizelgesi, k = 0..1 (Config SwallowTime):
--   0-0.27 Soul ele uçar, kol uzanır · 0.27-0.45 el ağza gider, ağız açılır · 0.45-0.55 Soul küçülüp yutulur
--   0.55-0.64 yutkunma · 0.6-1 parıldama: ışınlar, kıvılcımlar, kollar kalkar ve iner
local function stepSwallow(current: Swallow)
	local k = (os.clock() - current.Start) / SETTINGS.SwallowTime
	if k >= 1 then
		endSwallow()
		return
	end
	local reach = ramp(k, 0, 0.2) * (1 - ramp(k, 0.5, 0.62))
	local toMouth = ramp(k, 0.27, 0.42) * (1 - ramp(k, 0.5, 0.62))
	local cheer = ramp(k, 0.6, 0.7) * (1 - ramp(k, 0.86, 1))
	local gulp = ramp(k, 0.52, 0.57) * (1 - ramp(k, 0.57, 0.64))
	local hasElbow = joints.RightElbow ~= nil

	bend("RightShoulder", {
		Pitch = math.rad(80) * reach + math.rad(if hasElbow then -12 else 42) * toMouth + math.rad(150) * cheer,
		Yaw = math.rad(-20) * reach + math.rad(if hasElbow then 55 else 58) * toMouth,
		Roll = math.rad(-28) * cheer,
	})
	bend("RightElbow", { Pitch = math.rad(15) * reach + math.rad(105) * toMouth, Yaw = 0, Roll = 0 })
	bend("LeftShoulder", { Pitch = math.rad(150) * cheer, Yaw = 0, Roll = math.rad(28) * cheer })
	local lookUp = ramp(k, 0.3, 0.44) * (1 - ramp(k, 0.52, 0.57))
	bend("Neck", { Pitch = math.rad(16) * lookUp - math.rad(12) * gulp + math.rad(10) * cheer, Yaw = 0, Roll = 0 })
	setJaw(math.max(ramp(k, 0.32, 0.42) * (1 - ramp(k, 0.5, 0.54)), 0.55 * cheer))

	local parent = host
	if parent == nil then
		return
	end
	local tall = parent.AbsoluteSize.Y
	-- Uçan ikon: kaynaktan ele yay çizer, elde kalır, ağza girerken küçülür.
	local icon = current.Icon
	local eaten = ramp(k, 0.45, 0.54)
	if k < 0.54 then
		local fly = ramp(k, 0.02, 0.27)
		local hold = handPosition():Lerp(mouthPosition(), ramp(k, 0.4, 0.5))
		local layer = icon.Parent :: GuiObject
		local target = toScreen(hold) - layer.AbsolutePosition
		local spot = current.From:Lerp(target, fly)
		local lift = math.sin(fly * math.pi) * tall * 0.16
		local handSize = tall * 0.2
		local size = (current.Size + (handSize - current.Size) * fly) * (1 - eaten)
		icon.Visible = true
		icon.Position = UDim2.fromOffset(spot.X, spot.Y - lift)
		icon.Size = UDim2.fromOffset(size, size)
	else
		icon.Visible = false
	end

	setShine(current.Color, ramp(k, 0.56, 0.64) * (1 - ramp(k, 0.8, 1)))
	stepSparks(current.Color, k * 90, math.clamp((k - 0.6) / 0.3, 0, 1), tall)
end

-- Parçanın en alt noktasının yüksekliği (dönük olsa da).
local function bottomOf(object: BasePart): number
	local spot, half = object.CFrame, object.Size / 2
	return spot.Y
		- math.abs(spot.RightVector.Y) * half.X
		- math.abs(spot.UpVector.Y) * half.Y
		- math.abs(spot.LookVector.Y) * half.Z
end

-- Karakteri sunağa oturtur ve açılışta kadraj için boyunu ölçer.
local function stepGround()
	local now = os.clock()
	local passed = math.min(now - lastStep, 0.1)
	lastStep = now
	local current, head = copy, cloneHead
	if current == nil or #feet == 0 then
		return
	end
	-- Emote gerçek karakterin zeminine göre oynar: indirme payı geçici olarak kalkar, yeniden ölçülmez.
	local share = if emote then emote.Weight else 0
	if share > 0 or lifted then
		lifted = share > 0
		current:Place(CFrame.new(0, -drop * (1 - share), 0) * CFrame.Angles(0, math.pi, 0))
		return
	end
	local lowest = math.huge
	for _, foot in feet do
		lowest = math.min(lowest, bottomOf(foot))
	end
	local settling = now < settleUntil
	local rate = if settling or lowest < 0 then SETTLE_RATE else SINK_RATE
	local ease = 1 - math.exp(-rate * passed)
	if settling and head then
		local tall = head.Position.Y + head.Size.Y / 2 - lowest + HAIR
		height += (math.clamp(tall, MIN_HEIGHT, MAX_HEIGHT) - height) * ease
	end
	local target = math.clamp(drop + lowest * ease, 0, MAX_DROP)
	if math.abs(target - drop) > 0.001 then
		drop = target
		current:Place(CFrame.new(0, -drop, 0) * CFrame.Angles(0, math.pi, 0))
	end
end

-- Süzülme: sahneyi eski yeriyle yeni yeri arasına koyar, o anki boyunu (piksel) döndürür.
local function stepTravel(parent: GuiObject, frame: Frame): Vector2
	local size = parent.AbsoluteSize
	local current = travel
	if current == nil or not current.Moved then
		return size
	end
	local left = (1 - math.min((os.clock() - current.Start) / current.Time, 1)) ^ 3
	if left <= 0 then
		travel = nil
		frame.Position, frame.Size = UDim2.new(), UDim2.fromScale(1, 1)
		return size
	end
	local now = size:Lerp(current.Size, left)
	local offset = (current.Position - parent.AbsolutePosition) * left / size
	frame.Position = UDim2.fromScale(offset.X, offset.Y)
	frame.Size = UDim2.fromScale(now.X / size.X, now.Y / size.Y)
	return now
end

local function step()
	if travel and not travel.Moved and os.clock() - travel.Start > TRAVEL_HOLD then
		SoulStage.Close()
	end
	local parent, eye, frame = host, camera, mover
	if parent == nil or eye == nil or frame == nil or parent.AbsoluteSize.Y <= 0 then
		return
	end
	stepGround()
	-- Kadraj: karakterin boyu yüksekliğin CharacterShare'i; dar panelde kaide sığana kadar uzaklaşır.
	local size = stepTravel(parent, frame)
	local visible = math.max(height / STAGE.CharacterShare, MIN_WIDTH * size.Y / size.X)
	local distance = visible / (2 * math.tan(math.rad(STAGE.FieldOfView) / 2))
	-- Altta kaideye pay: bakılan nokta karakterin ortasının biraz altında.
	eye.CFrame = CFrame.new(0, height / 2 - 0.98, 0) * CFrame.Angles(-TILT, 0, 0) * CFrame.new(0, 0, distance)
	stepCrystals()
	if swallow then
		stepSwallow(swallow)
	elseif levelUp then
		stepLevelUp(levelUp)
	else
		showAura(0.85 + 0.15 * math.sin(os.clock() * FULL_TURN / 3))
	end
end

function SoulStage.IsOpen(): boolean
	return host ~= nil
end

function SoulStage.Close()
	if host == nil then
		return
	end
	endSwallow()
	endLevelUp()
	if travel and not travel.Moved and os.clock() - travel.Start <= TRAVEL_HOLD then
		return -- sahne yeni sekmeye taşınacak
	end
	travel = nil
	for _, connection in connections do
		connection:Disconnect()
	end
	for _, object in objects do
		object:Destroy()
	end
	table.clear(connections)
	table.clear(objects)
	table.clear(sparks)
	table.clear(joints)
	table.clear(lights)
	table.clear(crystals)
	host, mover, viewport, camera = nil, nil, nil, nil
	copy, clone, cloneHead, cloneHand = nil, nil, nil, nil
	emote, lifted = nil, false
	table.clear(feet)
	aura, rays, burst = nil, nil, nil
end

-- Sahneyi parent'ın içine kurar (başka yerde açıksa oradan taşınır).
function SoulStage.Open(parent: GuiObject)
	local current, frame = travel, mover
	if host == parent then
		return
	end
	if host and frame and current and not current.Moved then
		host = parent
		current.Moved, current.Start = true, os.clock()
		frame.Parent = parent
		step()
		return
	end
	SoulStage.Close()
	host = parent
	buildScene(parent)
	step()
	table.insert(connections, RunService.RenderStepped:Connect(step))
	table.insert(connections, RunService.PreSimulation:Connect(stepPose))
end

-- Sekme değişmeden hemen önce çağrılır: sıradaki Close sahneyi silmez, sıradaki Open onu yeni yerine süzer.
function SoulStage.Travel(time: number)
	if host then
		travel = {
			Position = host.AbsolutePosition,
			Size = host.AbsoluteSize,
			Start = os.clock(),
			Time = time,
			Moved = false,
		}
	end
end

-- Kopya, açılırken karakterin o anki görünümünü alır; sahne açıkken kuşanılan item bununla yenilenir.
function SoulStage.SetLook(itemIds: { string })
	if clone then
		ItemLook.Dress(clone, itemIds)
	end
end

-- Kuşanılan Soul'un parıltısı (nil: yok). Yutma sürerken renk bitişte yazılır.
function SoulStage.SetAura(color: Color3?)
	auraColor = color
	if swallow == nil then
		tintFloor()
	end
	if host and swallow == nil then
		showAura(1)
	end
end

-- icon: ekranın kökünde, AnchorPoint'i ortada, gizli bir ImageLabel. from: ikonun üst parçasına göre başlangıç yeri.
-- done yutma bitince (ya da pencere kapanınca) çağrılır.
function SoulStage.Swallow(icon: GuiObject, from: Vector2, size: number, color: Color3, done: () -> ())
	if host == nil or clone == nil then
		done()
		return
	end
	endSwallow()
	endLevelUp()
	auraColor = nil
	showAura(0)
	swallow = {
		Icon = icon,
		From = from,
		Size = size,
		Color = color,
		Start = os.clock(),
		Done = done,
	}
end

-- Kuşanılan Soul seviye atladı. Yutma sürerken oynamaz.
function SoulStage.LevelUp(color: Color3)
	if host == nil or swallow then
		return
	end
	endLevelUp()
	levelUp = { Color = color, Start = os.clock() }
end

function SoulStage.IsSwallowing(): boolean
	return swallow ~= nil
end

return SoulStage
