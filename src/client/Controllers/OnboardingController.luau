--!strict
-- Yeni oyuncu rehberi (iş planı F3-9) ve lobideki silah seçimi. Sözleşme (docs/UI-sozlesmesi.md):
--   WeaponGui > OpenButton, WeaponFrame > TitleLabel, ListFrame, CloseButton
--     ListFrame'de "WeaponTemplate" (GuiButton, içinde isteğe bağlı NameLabel) varsa her silah için
--     kopyalanır; yoksa yer tutucu düğme çizilir.
--   TutorialGui > TutorialFrame > StepLabel, HintLabel, ActionButton, SkipButton
-- Adımlar Progression/Onboarding'den; sunucu TutorialState ile bildirir. İstemci sadece istek
-- gönderir: WeaponRequest ("Equip", silah) ve TutorialRequest ("FreeRoll" | "GoPortal" | "Skip").
-- Her iki ekran da sadece lobide görünür; rehber bitince TutorialGui kapanır.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Onboarding = require(ReplicatedStorage.Shared.Progression.Onboarding)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local LobbyMenu = require(script.Parent.Parent.Util.LobbyMenu)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)

local make, label, button = UiBuild.make, UiBuild.label, UiBuild.button
local Steps = Onboarding.Steps

local WEAPON_SPEC: UiBuild.Spec = {
	OpenButton = "GuiButton",
	WeaponFrame = "GuiObject",
	["WeaponFrame/TitleLabel"] = "TextLabel",
	["WeaponFrame/ListFrame"] = "GuiObject",
	["WeaponFrame/CloseButton"] = "GuiButton",
}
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

local weaponGui: ScreenGui
local weaponFrame: GuiObject
local listFrame: GuiObject
local weaponTemplate: GuiButton? = nil
local weaponButtons: { [string]: GuiButton } = {}
local tutorialGui: ScreenGui
local stepLabel: TextLabel
local hintLabel: TextLabel
local actionButton: GuiButton

local function weaponPlaceholder(screen: ScreenGui)
	LobbyMenu.hidden(screen)
	local panel = make("Frame", {
		Name = "WeaponFrame",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(360, 300),
		BackgroundColor3 = UiBuild.PANEL,
		BackgroundTransparency = 0.1,
		Visible = false,
	}, screen) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 10) }, panel)
	UiBuild.fitPanel(panel)
	label("TitleLabel", panel, { Position = UDim2.fromOffset(10, 8), Size = UDim2.new(1, -20, 0, 32) })
	local list = make("Frame", {
		Name = "ListFrame",
		Position = UDim2.fromOffset(20, 50),
		Size = UDim2.new(1, -40, 1, -110),
		BackgroundTransparency = 1,
	}, panel)
	make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, list)
	button("CloseButton", panel, "", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -10),
		Size = UDim2.fromOffset(140, 34),
	})
end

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

local function weaponName(id: string): string
	local weapon = Config.Weapons[id]
	return if weapon then Text.Get(weapon.DisplayNameKey) else id
end

local function setButtonText(entry: GuiButton, text: string)
	local nameLabel = entry:FindFirstChild("NameLabel", true)
	if nameLabel and nameLabel:IsA("TextLabel") then
		nameLabel.Text = text
	elseif entry:IsA("TextButton") then
		entry.Text = text
	end
end

-- Silah listesi: sahip olunan her başlangıç silahı için bir düğme (değişince güncellenir).
local function renderWeapons()
	for id, entry in weaponButtons do
		if table.find(state.Weapons, id) == nil then
			entry:Destroy()
			weaponButtons[id] = nil
		end
	end
	for index, id in state.Weapons do
		local entry = weaponButtons[id]
		if entry == nil then
			if weaponTemplate then
				entry = weaponTemplate:Clone()
				entry.Visible = true
			else
				entry = button(id, listFrame, "", { Size = UDim2.new(1, 0, 0, 40) })
			end
			local created = entry :: GuiButton
			created.Name = id
			created.Parent = listFrame
			created.Activated:Connect(function()
				Remotes.WeaponRequest:FireServer("Equip", id)
			end)
			weaponButtons[id] = created
		end
		local current = entry :: GuiButton
		current.LayoutOrder = index
		local equipped = id == state.Equipped
		setButtonText(current, if equipped then Text.Format("UI.Weapon.Equipped", weaponName(id)) else weaponName(id))
		current.BackgroundColor3 = if equipped then UiBuild.ACCENT else UiBuild.BUTTON
	end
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
	renderWeapons()
	renderTutorial()
	-- Silah adımı geçildiyse silah ekranı açık kalmasın.
	if state.Step ~= Steps.Weapon and weaponFrame.Visible and Onboarding.Active(state.Step) then
		weaponFrame.Visible = false
	end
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
		weaponFrame.Visible = true
	elseif state.Step == Steps.Roll then
		Remotes.TutorialRequest:FireServer("FreeRoll")
	elseif state.Step == Steps.Run then
		Remotes.TutorialRequest:FireServer("GoPortal")
	elseif state.Step == Steps.Chest then
		openFrame("EquipmentGui", "ChestFrame")
	end
end

local function updateRole()
	weaponGui.Enabled = inLobby()
	if not inLobby() then
		weaponFrame.Visible = false
	end
	renderTutorial()
end

local function bind()
	weaponGui = UiBuild.screen("WeaponGui", WEAPON_SPEC, weaponPlaceholder)
	weaponFrame = UiBuild.get(weaponGui, "WeaponFrame")
	listFrame = UiBuild.get(weaponGui, "WeaponFrame/ListFrame")
	local template = listFrame:FindFirstChild("WeaponTemplate")
	if template and template:IsA("GuiButton") then
		template.Visible = false
		weaponTemplate = template
	end
	UiBuild.setTexts(weaponGui, {
		OpenButton = "UI.Weapon.Open",
		["WeaponFrame/TitleLabel"] = "UI.Weapon.Title",
		["WeaponFrame/CloseButton"] = "UI.Gacha.Close",
	})
	-- Rehber diğer panellerin (Envanter, Günlük ...) arkasında kalır, onları örtmez.
	tutorialGui =
		UiBuild.screen("TutorialGui", TUTORIAL_SPEC, tutorialPlaceholder, { Enabled = false, DisplayOrder = -1 })
	stepLabel = UiBuild.get(tutorialGui, "TutorialFrame/StepLabel")
	hintLabel = UiBuild.get(tutorialGui, "TutorialFrame/HintLabel")
	actionButton = UiBuild.get(tutorialGui, "TutorialFrame/ActionButton")
	UiBuild.setTexts(tutorialGui, { ["TutorialFrame/SkipButton"] = "UI.Tutorial.Skip" })
	local skipButton = UiBuild.get(tutorialGui, "TutorialFrame/SkipButton") :: GuiButton
	local openButton = UiBuild.get(weaponGui, "OpenButton") :: GuiButton
	local closeButton = UiBuild.get(weaponGui, "WeaponFrame/CloseButton") :: GuiButton
	openButton.Activated:Connect(function()
		weaponFrame.Visible = not weaponFrame.Visible
	end)
	closeButton.Activated:Connect(function()
		weaponFrame.Visible = false
	end)
	actionButton.Activated:Connect(onAction)
	skipButton.Activated:Connect(function()
		Remotes.TutorialRequest:FireServer("Skip")
	end)
end

-- Test için: ekranın görünen hali.
function OnboardingController.GetState(_self: typeof(OnboardingController)): { [string]: any }
	local weapons = {}
	for _, id in state.Weapons do
		local entry = weaponButtons[id]
		local nameLabel = entry and entry:FindFirstChild("NameLabel", true)
		local text = if nameLabel and nameLabel:IsA("TextLabel")
			then nameLabel.Text
			elseif entry and entry:IsA("TextButton") then entry.Text
			else id
		table.insert(weapons, text)
	end
	return {
		Step = state.Step,
		Tutorial = tutorialGui.Enabled,
		Hint = hintLabel.Text,
		Action = if actionButton:IsA("TextButton") then actionButton.Text else "",
		Weapons = table.concat(weapons, " | "),
		WeaponFrame = weaponFrame.Visible,
	}
end

function OnboardingController:Init()
	bind()
	Remotes.TutorialState.OnClientEvent:Connect(onState)
	Remotes.RollResult.OnClientEvent:Connect(onRollResult)
	Text.OnChanged(function()
		renderWeapons()
		renderTutorial()
	end)
	ReplicatedStorage:GetAttributeChangedSignal("ServerRole"):Connect(updateRole)
	localPlayer:GetAttributeChangedSignal("InTraining"):Connect(renderTutorial)
	localPlayer:GetAttributeChangedSignal("FullScreenOpen"):Connect(renderTutorial)
	localPlayer:GetAttributeChangedSignal("ChestWindowOpen"):Connect(renderTutorial)
	updateRole()
end

function OnboardingController:Start() end

return OnboardingController
