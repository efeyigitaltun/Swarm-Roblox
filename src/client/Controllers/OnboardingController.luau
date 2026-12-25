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
local DesignKit = require(script.Parent.Parent.Util.DesignKit)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)
local EquipmentController = require(script.Parent.EquipmentController)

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

local STEP_COUNT = 4
local STEP_ICONS: { [number]: string } = {
	[Steps.Weapon] = "ui_i_equip",
	[Steps.Roll] = "ui_i_soul",
	[Steps.Run] = "ui_lobby_icon_quickjoin",
	[Steps.Chest] = "ui_i_bag",
}
local stepIcon: ImageLabel? = nil
local stepDots: { Frame } = {}

local function buildTutorial(screen: ScreenGui)
	local kit = DesignKit.new(1.18)
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local group =
		kit.group(screen, "TutorialGroup", "Center", 620, 210, DesignKit.at(650, 800, 1), DesignKit.at(267, 270, 0.5))
	local panel = kit.slate(group, "TutorialFrame", 0, 0, 620, 210, 32)
	panel.BackgroundTransparency = 0.15
	local icon = DesignKit.image(panel, "ui_i_bag", 26, 34, 130)
	icon.BackgroundTransparency = 1
	stepIcon = icon
	kit.text(panel, "StepLabel", 178, 42, 24, { Align = "Left", Width = 204, Color = DesignKit.YELLOW })
	for index = 1, STEP_COUNT do
		local dot = DesignKit.frame(panel, `Step_{index}`, 390 + (index - 1) * 52, 36, 46, 13)
		dot.BackgroundTransparency = 0
		kit.border(dot, DesignKit.INK, 3, 6)
		stepDots[index] = dot
	end
	kit.text(panel, "HintLabel", 178, 84, 17, { Align = "Left", Width = 416, Plain = true, Lines = 3 })
	kit.gloss(panel, "ActionButton", "Green", 178, 122, 280, 66, 27)
	kit.gloss(panel, "SkipButton", "Grey", 472, 122, 122, 66, 22)
	kit.follow(screen)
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
	-- Tam ekran Soul ve Envanter ekranlarında (Util/FullScreen), sandık ve oda pencerelerinde de gizlenir.
	tutorialGui.Enabled = active
		and inLobby()
		and localPlayer:GetAttribute("InTraining") ~= true
		and localPlayer:GetAttribute("FullScreenOpen") ~= true
		and localPlayer:GetAttribute("ChestWindowOpen") ~= true
		and localPlayer:GetAttribute("RoomWindowOpen") ~= true
	if not active then
		return
	end
	local key = STEP_KEYS[state.Step]
	stepLabel.Text = Text.Format("UI.Tutorial.Title", state.Step)
	if stepIcon then
		DesignKit.setImage(stepIcon, STEP_ICONS[state.Step])
	end
	for index, dot in stepDots do
		dot.BackgroundColor3 = if index < state.Step
			then DesignKit.GREEN
			elseif index == state.Step then DesignKit.YELLOW
			else DesignKit.WELL
	end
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
	local levels = if type(payload.WeaponLevels) == "table" then payload.WeaponLevels else {}
	EquipmentController:SetWeapons(state.Weapons, state.Equipped, state.Step == Steps.Weapon, levels)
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
		openFrame("ChestGui", "ChestFrame")
	end
end

local function bind()
	-- Rehber diğer panellerin (Envanter, Günlük ...) arkasında kalır, onları örtmez.
	tutorialGui = UiBuild.screen("TutorialGui", TUTORIAL_SPEC, buildTutorial, { Enabled = false, DisplayOrder = -1 })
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
	localPlayer:GetAttributeChangedSignal("RoomWindowOpen"):Connect(renderTutorial)
	renderTutorial()
end

function OnboardingController:Start() end

return OnboardingController
