--!strict
-- Yeni oyuncu rehberi (iş planı F3-9). Sözleşme (docs/UI-sozlesmesi.md):
--   TutorialGui > TutorialFrame > StepLabel, HintLabel, ActionButton, SkipButton
-- Adımlar Progression/Onboarding'den; sunucu TutorialState ile bildirir. İstemci sadece istek
-- gönderir: TutorialRequest ("FreeRoll" | "GoPortal" | "Skip"). Silah Envanter ekranında kuşanılır; aynı mesajdaki
-- silah listesini EquipmentController'a bu modül verir. Sadece lobide görünür, rehber bitince kapanır.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Onboarding = require(ReplicatedStorage.Shared.Progression.Onboarding)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)
local EquipmentController = require(script.Parent.EquipmentController)

local make, label, button = UiBuild.make, UiBuild.label, UiBuild.button
local Steps = Onboarding.Steps

local TUTORIAL_SPEC: UiBuild.Spec = {
	TutorialFrame = "GuiObject",
	["TutorialFrame/StepLabel"] = "TextLabel",
	["TutorialFrame/HintLabel"] = "TextLabel",
	["TutorialFrame/ActionButton"] = "GuiButton",
	["TutorialFrame/SkipButton"] = "GuiButton",
}

type State = { Step: number, Weapons: { string }, Equipped: string }

local OnboardingController = {}

local localPlayer = Players.LocalPlayer :: Player
local state: State = { Step = Steps.Done, Weapons = {}, Equipped = "" }
local rollText: string? = nil -- bedava roll'un sonucu (bir sonraki adımın üstünde gösterilir)

local tutorialGui: ScreenGui
local stepLabel: TextLabel
local hintLabel: TextLabel
local actionButton: GuiButton

local function tutorialPlaceholder(screen: ScreenGui)
	local panel = make("Frame", {
		Name = "TutorialFrame",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 70),
		Size = UDim2.fromOffset(460, 128),
		BackgroundColor3 = UiBuild.PANEL,
		BackgroundTransparency = 0.1,
	}, screen) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 10) }, panel)
	make("UIStroke", { Color = UiBuild.ACCENT, Thickness = 2 }, panel)
	UiBuild.fitHeight(panel)
	label("StepLabel", panel, {
		Position = UDim2.fromOffset(14, 8),
		Size = UDim2.new(1, -28, 0, 24),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(255, 215, 90),
	})
	label("HintLabel", panel, {
		Position = UDim2.fromOffset(14, 36),
		Size = UDim2.new(1, -28, 0, 40),
		TextScaled = false,
		TextSize = 16,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Font = Enum.Font.Gotham,
	})
	button("ActionButton", panel, "", {
		Position = UDim2.new(0, 14, 1, -42),
		Size = UDim2.fromOffset(200, 34),
		BackgroundColor3 = UiBuild.ACCENT,
	})
	button("SkipButton", panel, "", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 1, -42),
		Size = UDim2.fromOffset(90, 34),
	})
end

local function inLobby(): boolean
	return ReplicatedStorage:GetAttribute("ServerRole") ~= "Run"
end

local STEP_KEYS: { [number]: string } = {
	[Steps.Weapon] = "Weapon",
	[Steps.Roll] = "Roll",
	[Steps.Run] = "Run",
	[Steps.Chest] = "Chest",
}

local function renderTutorial()
	local active = Onboarding.Active(state.Step) and STEP_KEYS[state.Step] ~= nil
	-- Antrenman alanında gizlenir: kuklayı ve üstündeki DPS yazısını kapatıyordu.
	-- Tam ekran Soul ve Envanter ekranlarında (Util/FullScreen) ve sandık penceresinde de gizlenir.
	tutorialGui.Enabled = active
		and inLobby()
		and localPlayer:GetAttribute("InTraining") ~= true
		and localPlayer:GetAttribute("FullScreenOpen") ~= true
		and localPlayer:GetAttribute("ChestWindowOpen") ~= true
	if not active then
		return
	end
	local key = STEP_KEYS[state.Step]
	stepLabel.Text = Text.Format("UI.Tutorial.Title", state.Step)
	local hint = if state.Step == Steps.Roll
		then Text.Format("UI.Tutorial.Roll.Hint", Text.Get(`Rarity.{Config.Onboarding.FreeRollMinRarity}`))
		else Text.Get(`UI.Tutorial.{key}.Hint`)
	if rollText and state.Step == Steps.Run then
		hint = `{rollText}\n{hint}`
	end
	hintLabel.Text = hint
	UiBuild.setTexts(tutorialGui, { ["TutorialFrame/ActionButton"] = `UI.Tutorial.{key}.Action` })
end

local function onState(payload: any)
	if type(payload) ~= "table" or type(payload.Step) ~= "number" or type(payload.Weapons) ~= "table" then
		return
	end
	state = { Step = payload.Step, Weapons = payload.Weapons, Equipped = tostring(payload.Equipped) }
	EquipmentController:SetWeapons(state.Weapons, state.Equipped, state.Step == Steps.Weapon)
	renderTutorial()
end

-- Bedava roll'un sonucu rehberde de gösterilir (Ruh Çağrısı ekranı kapalı olabilir).
local function onRollResult(payload: any)
	if state.Step ~= Steps.Run or type(payload) ~= "table" or type(payload.Results) ~= "table" then
		return
	end
	local first = payload.Results[1]
	local soul = type(first) == "table" and Config.Souls[first.SoulId]
	if soul then
		rollText =
			Text.Format("UI.Tutorial.RollResult", Text.Get(soul.DisplayNameKey), Text.Get(`Rarity.{soul.Rarity}`))
		renderTutorial()
	end
end

-- Başka bir ekranın çerçevesini açar (rehberin "sandığı aç" düğmesi).
local function openFrame(guiName: string, frameName: string)
	local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
	local screen = playerGui and playerGui:FindFirstChild(guiName)
	local target = screen and screen:FindFirstChild(frameName, true)
	if target and target:IsA("GuiObject") then
		target.Visible = true
	end
end

local function onAction()
	if state.Step == Steps.Weapon then
		EquipmentController:OpenWeapons()
	elseif state.Step == Steps.Roll then
		Remotes.TutorialRequest:FireServer("FreeRoll")
	elseif state.Step == Steps.Run then
		Remotes.TutorialRequest:FireServer("GoPortal")
	elseif state.Step == Steps.Chest then
		openFrame("EquipmentGui", "ChestFrame")
	end
end

local function bind()
	-- Rehber diğer panellerin (Envanter, Günlük ...) arkasında kalır, onları örtmez.
	tutorialGui =
		UiBuild.screen("TutorialGui", TUTORIAL_SPEC, tutorialPlaceholder, { Enabled = false, DisplayOrder = -1 })
	stepLabel = UiBuild.get(tutorialGui, "TutorialFrame/StepLabel")
	hintLabel = UiBuild.get(tutorialGui, "TutorialFrame/HintLabel")
	actionButton = UiBuild.get(tutorialGui, "TutorialFrame/ActionButton")
	UiBuild.setTexts(tutorialGui, { ["TutorialFrame/SkipButton"] = "UI.Tutorial.Skip" })
	local skipButton = UiBuild.get(tutorialGui, "TutorialFrame/SkipButton") :: GuiButton
	actionButton.Activated:Connect(onAction)
	skipButton.Activated:Connect(function()
		Remotes.TutorialRequest:FireServer("Skip")
	end)
end

-- Test için: ekranın görünen hali.
function OnboardingController.GetState(_self: typeof(OnboardingController)): { [string]: any }
	return {
		Step = state.Step,
		Tutorial = tutorialGui.Enabled,
		Hint = hintLabel.Text,
		Action = if actionButton:IsA("TextButton") then actionButton.Text else "",
		Weapons = table.concat(state.Weapons, " | "),
		Equipped = state.Equipped,
	}
end

function OnboardingController:Init()
	bind()
	Remotes.TutorialState.OnClientEvent:Connect(onState)
	Remotes.RollResult.OnClientEvent:Connect(onRollResult)
	Text.OnChanged(renderTutorial)
	ReplicatedStorage:GetAttributeChangedSignal("ServerRole"):Connect(renderTutorial)
	localPlayer:GetAttributeChangedSignal("InTraining"):Connect(renderTutorial)
	localPlayer:GetAttributeChangedSignal("FullScreenOpen"):Connect(renderTutorial)
	localPlayer:GetAttributeChangedSignal("ChestWindowOpen"):Connect(renderTutorial)
	renderTutorial()
end

function OnboardingController:Start() end

return OnboardingController
