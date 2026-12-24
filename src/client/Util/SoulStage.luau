--!strict
-- Envanter penceresindeki 3D sahne (Ekipman ve Soul tarafı ortak): oyuncunun kendi karakterinin kopyası bir kaidenin
-- üstünde, pencerenin içindeki bir ViewportFrame'de durur. Oyunun kamerasına ve kontrollerine dokunmaz.
--   * Open(host): sahne host'un içine kurulur. Close: silinir.
--   * SetLook: kuşanılan item'lar kopyada görünür (Shared/ItemLook).
--   * SetAura: kuşanılan Soul'un nadirlik rengi karakterin arkasında parlar.
--   * Swallow: uçan Soul ikonu ele gelir, el ağza gider, Soul yutulur, karakter parıldar.
-- Eklemler elle (Transform, animasyonun üstüne) hareket eder: R6'da Motor6D, R15'te AnimationConstraint. Animasyon
-- asset'i gerekmez. Eklem bulunamazsa (alışılmadık avatar) Soul doğrudan ağza uçar.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ItemLook = require(ReplicatedStorage.Shared.ItemLook)
local SETTINGS = require(ReplicatedStorage.Shared.Config.SoulScreen)
local CharacterCopy = require(script.Parent.CharacterCopy)

local STAGE = SETTINGS.Stage
local MIN_HEIGHT, MAX_HEIGHT = 5, 8.5 -- stud; kadraj karakterin boyuna göre, bu sınırlar içinde
local MIN_WIDTH = 6.4 -- stud; kaide dar panelde kesilmesin
local TILT = math.rad(8) -- kamera hafif yukarıdan bakar
local FULL_TURN = math.pi * 2
local AMBIENT, LIGHT = Color3.fromRGB(190, 184, 214), Color3.fromRGB(255, 247, 235)
local SPARKS = 14 -- yutunca saçılan kıvılcım

type Joint = {
	Motor: Motor6D | AnimationConstraint,
	Rest: CFrame, -- eklemin bağlı olduğu parçadaki dönüşü
	Offset: CFrame?, -- animasyonun üstüne eklenen poz
	Base: CFrame, -- animasyonun son verdiği poz
	Written: CFrame?, -- bizim son yazdığımız (animasyon durduysa üst üste binmesin)
}
type Pose = { Pitch: number, Yaw: number, Roll: number }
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
local viewport: ViewportFrame? = nil
local camera: Camera? = nil
local clone: Model? = nil
local cloneHead: BasePart? = nil
local cloneHand: BasePart? = nil
local joints: { [string]: Joint } = {}
local connections: { RBXScriptConnection } = {}
local height = 6
local objects: { Instance } = {} -- kapanınca silinenler
local aura: ImageLabel? = nil
local auraColor: Color3? = nil
local rays: ImageLabel? = nil
local burst: ImageLabel? = nil
local sparks: { ImageLabel } = {}
local swallow: Swallow? = nil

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
	local copy = CharacterCopy.new(localPlayer, world)
	if copy == nil then
		return nil
	end
	-- Kopya kameraya bakar (kamera sahnenin +Z tarafında; karakterin önü -Z).
	copy:Place(CFrame.Angles(0, math.pi, 0))
	table.clear(joints)
	for name, aliases in JOINT_NAMES do
		local joint = findJoint(copy.Model, aliases)
		if joint then
			joints[name] = joint
		end
	end
	local head = copy.Model:FindFirstChild("Head")
	cloneHead = if head and head:IsA("BasePart") then head else nil
	local hand = copy.Model:FindFirstChild("RightHand") or copy.Model:FindFirstChild("Right Arm")
	cloneHand = if hand and hand:IsA("BasePart") then hand else nil
	height = math.clamp(copy.Model:GetExtentsSize().Y, MIN_HEIGHT, MAX_HEIGHT)
	return copy.Model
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

local function buildScene(parent: GuiObject)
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
	view.Size = UDim2.fromScale(1, 1)
	view.ZIndex = 2
	view.Ambient = AMBIENT
	view.LightColor = LIGHT
	view.LightDirection = Vector3.new(0.4, -0.6, -1)
	table.insert(objects, view)
	viewport = view

	-- WorldModel olmadan ViewportFrame içinde animasyon oynamaz.
	local world = Instance.new("WorldModel")
	world.Parent = view
	-- Kaide: üstte açık halkalı küçük basamak, altta geniş taban.
	CharacterCopy.disc(world, CFrame.identity, "Ring", 0, 0.12, 4.45, Color3.fromRGB(255, 236, 170))
	CharacterCopy.disc(world, CFrame.identity, "Top", 0.02, 0.12, 4.2, Color3.fromRGB(126, 98, 205))
	CharacterCopy.disc(world, CFrame.identity, "Step", -0.1, 0.5, 4.85, Color3.fromRGB(112, 84, 190))
	CharacterCopy.disc(world, CFrame.identity, "Base", -0.55, 0.6, 5.7, Color3.fromRGB(78, 58, 160))

	local eye = Instance.new("Camera")
	eye.FieldOfView = STAGE.FieldOfView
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

	-- Parıldama: ışınlar döner, kıvılcımlar dışarı saçılıp söner.
	setShine(current.Color, ramp(k, 0.56, 0.64) * (1 - ramp(k, 0.8, 1)))
	if rays then
		rays.Rotation = k * 90
	end
	local flight = math.clamp((k - 0.6) / 0.3, 0, 1)
	for index, spark in sparks do
		local angle = index / SPARKS * FULL_TURN + index % 3 * 0.2
		local far = (0.3 + index % 4 * 0.07) * (1 - (1 - flight) ^ 2) * tall
		spark.ImageColor3 = if index % 2 == 0 then current.Color else Color3.new(1, 1, 1)
		spark.ImageTransparency = if flight > 0 then flight else 1
		spark.Position = UDim2.new(0.5, math.cos(angle) * far, 0.45, math.sin(angle) * far)
	end
end

local function step()
	local parent, eye = host, camera
	if parent == nil or eye == nil or parent.AbsoluteSize.Y <= 0 then
		return
	end
	-- Kadraj: karakterin boyu yüksekliğin CharacterShare'i; dar panelde kaide sığana kadar uzaklaşır.
	local size = parent.AbsoluteSize
	local visible = math.max(height / STAGE.CharacterShare, MIN_WIDTH * size.Y / size.X)
	local distance = visible / (2 * math.tan(math.rad(STAGE.FieldOfView) / 2))
	-- Altta kaideye pay: bakılan nokta karakterin ortasının biraz altında.
	eye.CFrame = CFrame.new(0, height / 2 - 0.5, 0) * CFrame.Angles(-TILT, 0, 0) * CFrame.new(0, 0, distance)
	if swallow then
		stepSwallow(swallow)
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
	host, viewport, camera, clone, cloneHead, cloneHand = nil, nil, nil, nil, nil, nil
	aura, rays, burst = nil, nil, nil
end

-- Sahneyi parent'ın içine kurar (başka yerde açıksa oradan taşınır).
function SoulStage.Open(parent: GuiObject)
	if host == parent then
		return
	end
	SoulStage.Close()
	host = parent
	buildScene(parent)
	step()
	table.insert(connections, RunService.RenderStepped:Connect(step))
	table.insert(connections, RunService.PreSimulation:Connect(applyPose))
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

function SoulStage.IsSwallowing(): boolean
	return swallow ~= nil
end

return SoulStage
