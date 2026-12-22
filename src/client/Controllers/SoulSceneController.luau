--!strict
-- Mythic ulti sahnesi: kamera kısa süre karakterin çevresinde döner, sinema şeritleri ve Soul'un adı çıkar, varsa
-- karakterin ulti animasyonu oynar (Config Ultimate.SceneTime, SceneColor, SceneAnimationId). Sadece ultiyi atan görür,
-- run durmaz (boss sinematiğinden farkı); hasar almazlığı sunucu verir.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Text = require(ReplicatedStorage.Shared.Localization.Text)

local BAR_HEIGHT = 0.12 -- ekranın oranı
local DISTANCE_FROM, DISTANCE_TO = 13, 8 -- stud; kamera yaklaşır
local ORBIT_DEG = 50 -- sahne boyunca kameranın döndüğü açı
local HEIGHT = 2 -- stud; kameranın köke göre yüksekliği
local FADE = 0.2 -- sahnenin açılış ve kapanış payı (0..1)
local RENDER_NAME = "SwarmSoulScene"

local SoulSceneController = {
	Name = "SoulSceneController",
}

local localPlayer = Players.LocalPlayer
local gui: ScreenGui
local topBar: Frame
local bottomBar: Frame
local titleLabel: TextLabel
local stopCurrent: ((boolean?) -> ())? = nil

local function makeBar(name: string, anchorY: number): Frame
	local bar = Instance.new("Frame")
	bar.Name = name
	bar.BorderSizePixel = 0
	bar.BackgroundColor3 = Color3.new(0, 0, 0)
	bar.AnchorPoint = Vector2.new(0, anchorY)
	bar.Position = UDim2.fromScale(0, anchorY)
	bar.Size = UDim2.fromScale(1, 0)
	bar.Parent = gui
	return bar
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "SoulSceneGui"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 40
	gui.Enabled = false
	topBar = makeBar("TopBarFrame", 0)
	bottomBar = makeBar("BottomBarFrame", 1)
	titleLabel = Instance.new("TextLabel")
	titleLabel.Name = "TitleLabel"
	titleLabel.BackgroundTransparency = 1
	titleLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	titleLabel.Position = UDim2.fromScale(0.5, 0.78)
	titleLabel.Size = UDim2.fromScale(0.9, 0.09)
	titleLabel.Font = Enum.Font.GothamBlack
	titleLabel.TextScaled = true
	titleLabel.TextStrokeTransparency = 0.2
	titleLabel.Parent = gui
	gui.Parent = localPlayer:WaitForChild("PlayerGui")
end

local function playAnimation(character: Model, animationId: string?): AnimationTrack?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if animationId == nil or animator == nil then
		return nil
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = animationId
	local track = animator:LoadAnimation(animation)
	track.Priority = Enum.AnimationPriority.Action4
	track.Looped = false
	track:Play(0.05)
	return track
end

local function play(soulId: unknown)
	local soul = if type(soulId) == "string" then Config.Souls[soulId] else nil
	local ultimate = soul and soul.Ultimate
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local camera = workspace.CurrentCamera
	-- Boss sinematiği kamerayı kullanıyorsa (Scriptable) sahne oynamaz.
	if
		soul == nil
		or ultimate == nil
		or character == nil
		or not (root and root:IsA("BasePart"))
		or camera == nil
		or camera.CameraType == Enum.CameraType.Scriptable
	then
		return
	end
	local rootPart: BasePart = root
	if stopCurrent then
		stopCurrent()
	end
	local duration = math.max(ultimate.SceneTime or 0, 0.1)
	local savedType = camera.CameraType
	local track = playAnimation(character, ultimate.SceneAnimationId)
	local started = os.clock()
	local bossCinematic = ReplicatedStorage:GetAttribute("BossCinematic")
	local look = rootPart.CFrame.LookVector
	local startAngle = math.atan2(look.X, look.Z) - math.rad(ORBIT_DEG / 2)

	titleLabel.Text = Text.Get(soul.DisplayNameKey)
	titleLabel.TextColor3 = ultimate.SceneColor or Color3.new(1, 1, 1)
	gui.Enabled = true
	camera.CameraType = Enum.CameraType.Scriptable

	-- cameraTaken: kamerayı boss sinematiği aldı, geri vermeyi de o yapar.
	local function stop(cameraTaken: boolean?)
		stopCurrent = nil
		RunService:UnbindFromRenderStep(RENDER_NAME)
		gui.Enabled = false
		if not cameraTaken then
			camera.CameraType = savedType
		end
		if track then
			track:Stop(0.1)
		end
	end
	stopCurrent = stop

	RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 1, function()
		local alpha = (os.clock() - started) / duration
		if alpha >= 1 or rootPart.Parent == nil then
			stop()
			return
		elseif ReplicatedStorage:GetAttribute("BossCinematic") ~= bossCinematic then
			stop(true)
			return
		end
		local shown = math.clamp(math.min(alpha, 1 - alpha) / FADE, 0, 1)
		topBar.Size = UDim2.fromScale(1, BAR_HEIGHT * shown)
		bottomBar.Size = UDim2.fromScale(1, BAR_HEIGHT * shown)
		titleLabel.TextTransparency = 1 - shown
		titleLabel.TextStrokeTransparency = 1 - 0.8 * shown
		local angle = startAngle + math.rad(ORBIT_DEG) * alpha
		local distance = DISTANCE_FROM + (DISTANCE_TO - DISTANCE_FROM) * alpha
		local focus = rootPart.Position + Vector3.new(0, 1, 0)
		camera.CFrame =
			CFrame.lookAt(focus + Vector3.new(math.sin(angle) * distance, HEIGHT, math.cos(angle) * distance), focus)
	end)
end

function SoulSceneController:Init()
	build()
	Remotes.SoulScene.OnClientEvent:Connect(play)
end

function SoulSceneController:Start() end

return SoulSceneController
