--!strict
-- Soul ekranının 3D sahnesi: oyuncunun kendi karakterinin kopyası bir kaidenin üstünde durur (sadece bu istemcide).
--   * Open: kamera sahneye geçer; karakter ortada başlar, kamera kayarak onu ekranın solundaki yerine alır.
--   * SetLook: kuşanılan item'lar kopyada görünür (Shared/ItemLook).
--   * SetAura: kuşanılan Soul'un nadirlik rengi karakterin arkasında parlar.
--   * Swallow: uçan Soul ikonu ele gelir, el ağza gider, Soul yutulur, karakter parıldar.
--   * Close: kamera, bulanıklık ve kontroller eski hâline döner, kopya silinir.
-- Eklemler elle (Transform, animasyonun üstüne) hareket eder: R6'da Motor6D, R15'te AnimationConstraint. Animasyon
-- asset'i gerekmez. Eklem bulunamazsa (alışılmadık avatar) Soul doğrudan ağza uçar.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ItemLook = require(ReplicatedStorage.Shared.ItemLook)
local SETTINGS = require(ReplicatedStorage.Shared.Config.SoulScreen)

local RENDER_NAME = "SwarmSoulStage"
local STAGE = SETTINGS.Stage
local MIN_HEIGHT, MAX_HEIGHT = 5, 8.5 -- stud; kadraj karakterin boyuna göre, bu sınırlar içinde
local CENTER_Y = 0.51 -- karakterin ortası ekranın bu yüksekliğinde
local TILT = math.rad(4) -- kamera hafif yukarıdan bakar
local FULL_TURN = math.pi * 2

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
	From: Vector2, -- ekranda (piksel)
	Size: number, -- ikonun başlangıç boyu (piksel)
	Color: Color3,
	Start: number,
	Burst: boolean,
	Done: () -> (),
}

local SoulStage = {}

local localPlayer = Players.LocalPlayer :: Player
local isOpen = false
local folder: Folder? = nil
local clone: Model? = nil
local cloneHead: BasePart? = nil
local cloneHand: BasePart? = nil
local joints: { [string]: Joint } = {}
local poseConnection: RBXScriptConnection? = nil
local height = 6
local openedAt = 0
local targetShare = 0.18 -- karakterin ekrandaki yatay yeri (0..1)
local targetHeight = CENTER_Y -- karakterin ortasının ekrandaki yüksekliği
local savedType: Enum.CameraType = Enum.CameraType.Custom
local savedCFrame = CFrame.identity
local savedFov = 70
local disabledDof: { DepthOfFieldEffect } = {}
local blur: DepthOfFieldEffect? = nil
local aura: ImageLabel? = nil
local auraColor: Color3? = nil
local rays: ImageLabel? = nil
local burst: ImageLabel? = nil
local highlight: Highlight? = nil
local light: PointLight? = nil
local sparks: ParticleEmitter? = nil
local swallow: Swallow? = nil

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- a..b arasında 0'dan 1'e yumuşak geçiş.
local function ramp(t: number, a: number, b: number): number
	return smooth((t - a) / (b - a))
end

local function origin(): CFrame
	return CFrame.new(STAGE.Position) * CFrame.Angles(0, math.rad(STAGE.Yaw), 0)
end

local function part(name: string, props: { [string]: any }): Part
	local object = Instance.new("Part")
	object.Name = name
	object.Anchored = true
	object.CanCollide = false
	object.CanQuery = false
	object.CanTouch = false
	object.CastShadow = false
	object.Material = Enum.Material.SmoothPlastic
	for key, value in props do
		(object :: any)[key] = value
	end
	object.Parent = folder
	return object
end

local function disc(name: string, y: number, thickness: number, diameter: number, color: Color3, neon: boolean?)
	part(name, {
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(thickness, diameter, diameter),
		CFrame = origin() * CFrame.new(0, y - thickness / 2, 0) * CFrame.Angles(0, 0, math.pi / 2),
		Color = color,
		Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic,
	})
end

-- Karakterin arkasında ışık görseli (BillboardGui: hep kameraya bakar).
local function glow(name: string, image: string, size: number, back: number): ImageLabel
	local holder = part(name, {
		Size = Vector3.one * 0.2,
		Transparency = 1,
		CFrame = origin() * CFrame.new(0, height * 0.52, -back),
	})
	local board = Instance.new("BillboardGui")
	board.Size = UDim2.fromScale(size, size)
	board.LightInfluence = 0
	board.Brightness = 1.3
	board.Adornee = holder
	board.Parent = holder
	local label = Instance.new("ImageLabel")
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(1, 1)
	label.Image = image
	label.ImageTransparency = 1
	label.Parent = board
	return label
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

local function buildClone(): Model?
	local character = localPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character == nil or humanoid == nil or humanoid.RootPart == nil then
		return nil
	end
	local archivable = character.Archivable
	character.Archivable = true
	local copy = character:Clone()
	character.Archivable = archivable
	if copy == nil then
		return nil
	end
	copy.Name = "SoulStageCharacter"
	local idleId: string? = nil
	local animate = copy:FindFirstChild("Animate")
	local idle = animate and animate:FindFirstChild("idle")
	local animation = idle and idle:FindFirstChildOfClass("Animation")
	if animation then
		idleId = animation.AnimationId
	end
	for _, object in copy:GetDescendants() do
		if object:IsA("BasePart") then
			object.CanCollide = false
			object.CanQuery = false
			object.CanTouch = false
			object.Massless = true
			object.LocalTransparencyModifier = 0
			object.Anchored = object.Name == "HumanoidRootPart"
		elseif
			object:IsA("LuaSourceContainer")
			or object:IsA("Tool")
			or object:IsA("ForceField")
			or object:IsA("Highlight")
			or object:IsA("BillboardGui")
			or object:IsA("Sound")
		then
			object:Destroy()
		end
	end
	local body = copy:FindFirstChildOfClass("Humanoid") :: Humanoid
	body.EvaluateStateMachine = false
	body.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	body.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff

	local root = copy:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		copy:Destroy()
		return nil
	end
	local feet = if body.RigType == Enum.HumanoidRigType.R6 then 3 else body.HipHeight + root.Size.Y / 2
	-- Kopya kameraya bakar (kamera sahnenin +Z tarafında; karakterin önü -Z).
	local pivot = origin() * CFrame.new(0, feet, 0) * CFrame.Angles(0, math.pi, 0)
	copy:PivotTo(pivot * root.CFrame:ToObjectSpace(copy:GetPivot()))

	table.clear(joints)
	for name, aliases in JOINT_NAMES do
		local joint = findJoint(copy, aliases)
		if joint then
			joints[name] = joint
		end
	end
	local head = copy:FindFirstChild("Head")
	cloneHead = if head and head:IsA("BasePart") then head else nil
	local hand = copy:FindFirstChild("RightHand") or copy:FindFirstChild("Right Arm")
	cloneHand = if hand and hand:IsA("BasePart") then hand else nil

	copy.Parent = folder
	height = math.clamp(copy:GetExtentsSize().Y, MIN_HEIGHT, MAX_HEIGHT)
	local animator = body:FindFirstChildOfClass("Animator")
	if animator and idleId then
		local clip = Instance.new("Animation")
		clip.AnimationId = idleId
		local ok, track = pcall(animator.LoadAnimation, animator, clip)
		if ok then
			track.Looped = true
			track:Play()
		end
	end
	return copy
end

local function buildScene()
	local holder = Instance.new("Folder")
	holder.Name = "SoulStage"
	holder.Parent = workspace
	folder = holder

	clone = buildClone()
	-- Kaide: üstte açık halkalı küçük basamak, altta geniş taban.
	disc("Ring", 0, 0.12, 4.45, Color3.fromRGB(255, 236, 170), true)
	disc("Top", 0.02, 0.12, 4.2, Color3.fromRGB(126, 98, 205))
	disc("Step", -0.1, 0.5, 4.85, Color3.fromRGB(112, 84, 190))
	disc("Base", -0.55, 0.6, 5.7, Color3.fromRGB(78, 58, 160))
	-- Lobiyi arkada geri plana iten yarı saydam mor perde.
	part("Curtain", {
		Size = Vector3.new(160, 90, 0.2),
		CFrame = origin() * CFrame.new(0, 3, -16),
		Color = Color3.fromRGB(44, 26, 92),
		Material = Enum.Material.Neon,
		Transparency = 0.55, -- düşük grafik kalitesinde bulanıklık çizilmez, perde o zaman da yeter
	})

	local images = SETTINGS.Images
	aura = glow("Aura", images.ui_fx_flash, height * 1.75, 2)
	rays = glow("Rays", images.ui_fx_ray, height * 2.3, 1.8)
	burst = glow("Burst", images.ui_fx_glow, height * 1.6, 1.5)

	local lamp = part("Lamp", {
		Size = Vector3.one * 0.2,
		Transparency = 1,
		CFrame = origin() * CFrame.new(-3, height * 0.9, 8),
	})
	local point = Instance.new("PointLight")
	point.Range = 22
	point.Brightness = 1.4
	point.Color = Color3.fromRGB(255, 240, 225)
	point.Shadows = false
	point.Parent = lamp

	local core = part("Core", {
		Size = Vector3.new(2, 3, 1),
		Transparency = 1,
		CFrame = origin() * CFrame.new(0, height * 0.5, 0.8),
	})
	local flare = Instance.new("PointLight")
	flare.Range = 14
	flare.Brightness = 0
	flare.Shadows = false
	flare.Parent = core
	light = flare
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = if images.ui_fx_spark ~= ""
		then images.ui_fx_spark
		else "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Rate = 0
	emitter.Enabled = false
	emitter.Lifetime = NumberRange.new(0.6, 1.2)
	emitter.Speed = NumberRange.new(4, 9)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Drag = 2
	emitter.Rotation = NumberRange.new(0, 90)
	emitter.RotSpeed = NumberRange.new(-60, 60)
	emitter.LightEmission = 0.6
	emitter.LightInfluence = 0
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(0.3, 0.55),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Parent = core
	sparks = emitter

	if clone then
		local outline = Instance.new("Highlight")
		outline.FillTransparency = 1
		outline.OutlineTransparency = 1
		outline.DepthMode = Enum.HighlightDepthMode.Occluded
		outline.Adornee = clone
		outline.Parent = holder
		highlight = outline
	end
end

local function showAura(strength: number)
	local color = auraColor
	if aura then
		aura.ImageColor3 = color or Color3.new(1, 1, 1)
		aura.ImageTransparency = if color then 1 - 0.75 * strength else 1
	end
	if highlight then
		highlight.OutlineColor = color or Color3.new(1, 1, 1)
		highlight.OutlineTransparency = if color then 1 - 0.85 * strength else 1
	end
end

-- Ağzın dünya konumu (yüzün önünde, başın alt yarısında).
local function mouthPosition(): Vector3
	local head = cloneHead
	if head then
		return (head.CFrame * CFrame.new(0, -head.Size.Y * 0.2, -head.Size.Z * 0.55)).Position
	end
	return (origin() * CFrame.new(0, height * 0.75, 0.6)).Position
end

local function handPosition(): Vector3
	local hand = cloneHand
	if hand then
		return (hand.CFrame * CFrame.new(0, -hand.Size.Y * 0.45, 0)).Position
	end
	return mouthPosition()
end

local function toScreen(position: Vector3): Vector2
	local point = workspace.CurrentCamera:WorldToViewportPoint(position)
	return Vector2.new(point.X, point.Y)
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
	if rays and burst and light and highlight then
		rays.ImageTransparency = 1
		burst.ImageTransparency = 1
		light.Brightness = 0
		highlight.FillTransparency = 1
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

	-- Uçan ikon: kaynaktan ele yay çizer, elde kalır, ağza girerken küçülür.
	local icon = current.Icon
	local eaten = ramp(k, 0.45, 0.54)
	if k < 0.54 then
		local fly = ramp(k, 0.02, 0.27)
		local hold = handPosition():Lerp(mouthPosition(), ramp(k, 0.4, 0.5))
		local target = toScreen(hold)
		local spot = current.From:Lerp(target, fly)
		local lift = math.sin(fly * math.pi) * workspace.CurrentCamera.ViewportSize.Y * 0.08
		local handSize = workspace.CurrentCamera.ViewportSize.Y * 0.11
		local size = (current.Size + (handSize - current.Size) * fly) * (1 - eaten)
		icon.Visible = true
		icon.Position = UDim2.fromOffset(spot.X, spot.Y - lift)
		icon.Size = UDim2.fromOffset(size, size)
	else
		icon.Visible = false
	end

	-- Parıldama.
	if k >= 0.6 and not current.Burst then
		current.Burst = true
		if sparks then
			sparks.Color = ColorSequence.new(Color3.new(1, 1, 1), current.Color)
			sparks:Emit(28)
		end
	end
	local shine = ramp(k, 0.56, 0.64) * (1 - ramp(k, 0.8, 1))
	if rays and burst and light and highlight then
		rays.ImageTransparency = 1 - shine
		rays.Rotation = (k * 90) % 360
		rays.Size = UDim2.fromScale(0.6 + 0.4 * shine, 0.6 + 0.4 * shine)
		burst.ImageTransparency = 1 - 0.9 * shine
		light.Color = current.Color
		light.Brightness = 5 * shine
		highlight.FillColor = Color3.new(1, 0.95, 0.8):Lerp(current.Color, 0.25)
		highlight.FillTransparency = 1 - 0.7 * shine
		highlight.OutlineColor = current.Color
		highlight.OutlineTransparency = 1 - shine
	end
end

local function step()
	local camera = workspace.CurrentCamera
	local viewport = camera.ViewportSize
	if viewport.Y <= 0 then
		return
	end
	-- Kadraj: karakterin boyu ekran yüksekliğinin CharacterShare'i. Kamera dönmeden yana kayar.
	local visible = height / STAGE.CharacterShare
	local distance = visible / (2 * math.tan(math.rad(STAGE.FieldOfView) / 2))
	local width = visible * viewport.X / viewport.Y
	local slide = ramp(os.clock() - openedAt, 0.12, 0.12 + STAGE.SlideTime)
	local share = 0.5 + (targetShare - 0.5) * slide
	local side = (0.5 - share) * width
	local lookY = height / 2 + (targetHeight - 0.5) * visible
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = STAGE.FieldOfView
	camera.CFrame = origin() * CFrame.new(side, lookY, 0) * CFrame.Angles(-TILT, 0, 0) * CFrame.new(0, 0, distance)
	if blur then
		blur.FocusDistance = distance
	end
	-- Karakter kameraya bakar (yana kayınca yüzü yan dönmesin).
	local model = clone
	local root = model and model:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		local turn = math.atan2(side, distance)
		local place = origin() * CFrame.new(0, root.Position.Y - STAGE.Position.Y, 0)
		root.CFrame = place * CFrame.Angles(0, math.pi + turn, 0)
	end
	if swallow then
		stepSwallow(swallow)
	else
		showAura(0.85 + 0.15 * math.sin(os.clock() * FULL_TURN / 3))
	end
end

local function setControls(enabled: boolean)
	-- PlayerModule Roblox'un kendi betiği; değiştirilmişse kontrol kapatma atlanır.
	pcall(function()
		local scripts = localPlayer:FindFirstChild("PlayerScripts")
		local module = scripts and scripts:FindFirstChild("PlayerModule")
		if module then
			local controls = (require :: any)(module):GetControls()
			if enabled then
				controls:Enable()
			else
				controls:Disable()
			end
		end
	end)
end

function SoulStage.IsOpen(): boolean
	return isOpen
end

-- Karakterin ekrandaki yatay yeri (0 = sol kenar, 1 = sağ kenar).
function SoulStage.SetShare(share: number, centerY: number?)
	targetShare = share
	targetHeight = centerY or CENTER_Y
end

function SoulStage.Open()
	if isOpen then
		return
	end
	isOpen = true
	local camera = workspace.CurrentCamera
	savedType = if camera.CameraType == Enum.CameraType.Scriptable then Enum.CameraType.Custom else camera.CameraType
	savedCFrame = camera.CFrame
	savedFov = camera.FieldOfView
	setControls(false)
	buildScene()
	table.clear(disabledDof)
	for _, effect in Lighting:GetChildren() do
		if effect:IsA("DepthOfFieldEffect") and effect.Enabled then
			effect.Enabled = false
			table.insert(disabledDof, effect)
		end
	end
	local dof = Instance.new("DepthOfFieldEffect")
	dof.Name = "SoulStageBlur"
	dof.NearIntensity = 0
	dof.FarIntensity = STAGE.BlurFar
	dof.InFocusRadius = 10
	dof.Parent = Lighting
	blur = dof
	openedAt = os.clock()
	RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 1, step)
	poseConnection = RunService.PreSimulation:Connect(applyPose)
end

function SoulStage.Close()
	if not isOpen then
		return
	end
	endSwallow()
	isOpen = false
	RunService:UnbindFromRenderStep(RENDER_NAME)
	if poseConnection then
		poseConnection:Disconnect()
		poseConnection = nil
	end
	if folder then
		folder:Destroy()
	end
	if blur then
		blur:Destroy()
	end
	for _, effect in disabledDof do
		effect.Enabled = true
	end
	folder, clone, cloneHead, cloneHand, blur, highlight, light, sparks = nil, nil, nil, nil, nil, nil, nil, nil
	aura, rays, burst = nil, nil, nil
	table.clear(joints)
	local camera = workspace.CurrentCamera
	camera.FieldOfView = savedFov
	camera.CFrame = savedCFrame
	camera.CameraType = savedType
	setControls(true)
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
	if isOpen and swallow == nil then
		showAura(1)
	end
end

-- icon: ekranın kökünde, AnchorPoint'i ortada, gizli bir ImageLabel. done yutma bitince (ya da ekran kapanınca) çağrılır.
function SoulStage.Swallow(icon: GuiObject, from: Vector2, size: number, color: Color3, done: () -> ())
	if not isOpen or clone == nil then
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
		Burst = false,
		Done = done,
	}
end

function SoulStage.IsSwallowing(): boolean
	return swallow ~= nil
end

return SoulStage
