--!strict
-- Başarımlar ve Soul dex ekranı (iş planı F4-3, lobide). Sözleşme (docs/UI-sozlesmesi.md):
--   AchievementsGui > OpenButton, AchievementsFrame > TitleLabel, AchievementsTab, DexTab, CountLabel,
--   ListFrame, CloseButton
--     ListFrame'de "RowTemplate" (GuiObject: NameLabel, ProgressLabel, ClaimButton) varsa her satır için
--     kopyalanır; yoksa yer tutucu satır çizilir.
-- Durum sunucudan AchievementState ile gelir; istemci sadece ("Claim", başarım ID'si) gönderir.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local Types = require(ReplicatedStorage.Shared.Types)
local LobbyMenu = require(script.Parent.Parent.Util.LobbyMenu)
local Sfx = require(script.Parent.Parent.Util.Sfx)
local SoulInfo = require(script.Parent.Parent.Util.SoulInfo)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)

local make, label, button = UiBuild.make, UiBuild.label, UiBuild.button

local SPEC: UiBuild.Spec = {
	OpenButton = "GuiButton",
	AchievementsFrame = "GuiObject",
	["AchievementsFrame/TitleLabel"] = "TextLabel",
	["AchievementsFrame/AchievementsTab"] = "GuiButton",
	["AchievementsFrame/DexTab"] = "GuiButton",
	["AchievementsFrame/CountLabel"] = "TextLabel",
	["AchievementsFrame/ListFrame"] = "GuiObject",
	["AchievementsFrame/CloseButton"] = "GuiButton",
}
local ROW_SPEC: UiBuild.Spec = {
	NameLabel = "TextLabel",
	ProgressLabel = "TextLabel",
	ClaimButton = "GuiButton",
}

type State = {
	Values: { [string]: number },
	Claimed: { string },
	Owned: { [string]: number },
	Seen: { string },
}
type Row = {
	Frame: GuiObject,
	Name: TextLabel,
	Progress: TextLabel,
	Claim: GuiButton,
	Info: GuiButton,
	Id: string?,
	SoulId: string?,
}

local AchievementController = {}

local RARITY_ORDER = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" }

local state: State? = nil
local tab: "Achievements" | "Dex" = "Achievements"
local gui: ScreenGui
local frame: GuiObject
local openButton: GuiButton
local countLabel: TextLabel
local listFrame: GuiObject
local achievementsTab: GuiButton
local dexTab: GuiButton
local rowTemplate: GuiObject? = nil
local rows: { Row } = {}

local function placeholder(screen: ScreenGui)
	LobbyMenu.button(screen, "Achievements")
	local panel = make("Frame", {
		Name = "AchievementsFrame",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(500, 470),
		BackgroundColor3 = UiBuild.PANEL,
		BackgroundTransparency = 0.1,
		Visible = false,
	}, screen) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 10) }, panel)
	UiBuild.fitPanel(panel)
	label("TitleLabel", panel, { Position = UDim2.fromOffset(10, 8), Size = UDim2.new(1, -20, 0, 32) })
	button("AchievementsTab", panel, "", {
		Position = UDim2.fromOffset(16, 48),
		Size = UDim2.fromOffset(150, 30),
	})
	button("DexTab", panel, "", {
		Position = UDim2.fromOffset(174, 48),
		Size = UDim2.fromOffset(150, 30),
	})
	label("CountLabel", panel, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 52),
		Size = UDim2.fromOffset(150, 22),
		TextScaled = false,
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Right,
		Font = Enum.Font.Gotham,
		TextColor3 = Color3.fromRGB(190, 190, 210),
	})
	local list = make("ScrollingFrame", {
		Name = "ListFrame",
		Position = UDim2.fromOffset(16, 88),
		Size = UDim2.new(1, -32, 1, -142),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
	}, panel)
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, list)
	button("CloseButton", panel, "", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -10),
		Size = UDim2.fromOffset(140, 34),
	})
end

local function placeholderRow(): GuiObject
	local row = make("Frame", {
		Size = UDim2.new(1, -10, 0, 56),
		BackgroundColor3 = UiBuild.BUTTON,
		BackgroundTransparency = 0.3,
	}) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 8) }, row)
	label("NameLabel", row, {
		Position = UDim2.fromOffset(10, 5),
		Size = UDim2.new(1, -130, 0, 24),
		TextScaled = false,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	label("ProgressLabel", row, {
		Position = UDim2.fromOffset(10, 29),
		Size = UDim2.new(1, -130, 0, 22),
		TextScaled = false,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Font = Enum.Font.Gotham,
		TextColor3 = Color3.fromRGB(200, 200, 220),
	})
	button("ClaimButton", row, "", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(100, 34),
		BackgroundColor3 = Color3.fromRGB(40, 140, 90),
	})
	UiBuild.iconSlot(row, 46, { "NameLabel", "ProgressLabel" })
	return row
end

local function setButton(target: GuiButton, key: string, enabled: boolean)
	if target:IsA("TextButton") then
		target.Text = Text.Get(key)
	end
	target.Active = enabled
	target.AutoButtonColor = enabled
	target.BackgroundTransparency = if enabled then 0 else 0.6
	if target:IsA("TextButton") then
		target.TextTransparency = if enabled then 0 else 0.5
	end
end

local function getRow(index: number): Row
	local row = rows[index]
	if row then
		return row
	end
	local rowFrame = if rowTemplate then rowTemplate:Clone() else placeholderRow()
	rowFrame.Name = `Row{index}`
	rowFrame.Visible = true
	rowFrame.LayoutOrder = index
	rowFrame.Parent = listFrame
	local created: Row
	-- Soul dex satırında yetenek açıklamaları; başarımlarda ve görülmemiş Soul'da gizli.
	local info = SoulInfo.BindRow(rowFrame, function()
		return created.SoulId
	end, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(34, 34),
	})
	created = {
		Frame = rowFrame,
		Name = UiBuild.get(rowFrame, "NameLabel"),
		Progress = UiBuild.get(rowFrame, "ProgressLabel"),
		Claim = UiBuild.get(rowFrame, "ClaimButton"),
		Info = info,
		Id = nil,
		SoulId = nil,
	}
	created.Claim.Activated:Connect(function()
		if created.Id then
			Remotes.AchievementRequest:FireServer("Claim", created.Id)
		end
	end)
	rows[index] = created
	return created
end

-- Bitmiş ama alınmamışlar önce, sonra sürenler, en son alınmışlar.
local function sortedAchievements(current: State): { Types.AchievementConfig }
	local list = table.clone(Config.Achievements.Achievements)
	local function order(achievement: Types.AchievementConfig): number
		if table.find(current.Claimed, achievement.Id) then
			return 3
		end
		return if (current.Values[achievement.Kind] or 0) >= achievement.Target then 1 else 2
	end
	local index = {}
	for i, achievement in Config.Achievements.Achievements do
		index[achievement.Id] = i
	end
	table.sort(list, function(a, b)
		local oa, ob = order(a), order(b)
		return if oa ~= ob then oa < ob else index[a.Id] < index[b.Id]
	end)
	return list
end

local function renderAchievements(current: State): (number, boolean)
	local ready = false
	local list = sortedAchievements(current)
	for i, achievement in list do
		local row = getRow(i)
		local progress = math.min(current.Values[achievement.Kind] or 0, achievement.Target)
		local claimed = table.find(current.Claimed, achievement.Id) ~= nil
		local done = progress >= achievement.Target
		row.Id = achievement.Id
		row.SoulId = nil
		row.Info.Visible = false
		row.Frame.Visible = true
		row.Name.Text = Text.Get(achievement.NameKey)
		UiBuild.setIcon(row.Frame, nil)
		row.Progress.Text = `{Text.Format(`Achievement.Kind.{achievement.Kind}`, achievement.Target)}  ·  {Text.Format(
			"UI.Daily.Progress",
			progress,
			achievement.Target
		)}  ·  {UiBuild.rewardText(achievement.Reward)}`
		row.Claim.Visible = true
		setButton(row.Claim, if claimed then "UI.Daily.Claimed" else "UI.Daily.Claim", done and not claimed)
		ready = ready or (done and not claimed)
	end
	countLabel.Text = Text.Format("UI.Achievements.Count", #current.Claimed, #list)
	return #list, ready
end

local function renderDex(current: State): number
	local souls = {}
	for _, soul in Config.Souls do
		table.insert(souls, soul)
	end
	table.sort(souls, function(a, b)
		local ra = table.find(RARITY_ORDER, a.Rarity) or 0
		local rb = table.find(RARITY_ORDER, b.Rarity) or 0
		return if ra ~= rb then ra > rb else a.Id < b.Id
	end)
	local ownedCount, seenCount = 0, 0
	for i, soul in souls do
		local row = getRow(i)
		row.Id = nil
		row.Frame.Visible = true
		row.Claim.Visible = false
		local tier = current.Owned[soul.Id]
		local seen = table.find(current.Seen, soul.Id) ~= nil
		row.SoulId = if tier or seen then soul.Id else nil
		row.Info.Visible = row.SoulId ~= nil
		local rarity = Text.Get(`Rarity.{soul.Rarity}`)
		if tier then
			ownedCount += 1
			row.Name.Text = Text.Get(soul.DisplayNameKey)
			row.Progress.Text = Text.Format("UI.Dex.Owned", rarity, tier)
		elseif seen then
			seenCount += 1
			row.Name.Text = Text.Get(soul.DisplayNameKey)
			row.Progress.Text = Text.Format("UI.Dex.Seen", rarity)
		else
			row.Name.Text = Text.Get("UI.Dex.Unknown")
			row.Progress.Text = Text.Format("UI.Dex.UnknownHint", rarity)
		end
		-- Hiç görülmemiş Soul'un ikonu da gizlidir.
		UiBuild.setIcon(row.Frame, if tier or seen then soul.IconAssetId else nil)
		row.Name.TextTransparency = if tier then 0 elseif seen then 0.25 else 0.5
	end
	countLabel.Text = Text.Format("UI.Dex.Count", ownedCount, seenCount, #souls)
	return #souls
end

local function render()
	local current = state
	if current == nil then
		return
	end
	-- Hazır ödül var mı (sekmeden bağımsız: menü düğmesinde "(!)").
	local ready = false
	for _, achievement in Config.Achievements.Achievements do
		if
			(current.Values[achievement.Kind] or 0) >= achievement.Target
			and table.find(current.Claimed, achievement.Id) == nil
		then
			ready = true
		end
	end
	local shown = if tab == "Achievements" then renderAchievements(current) else renderDex(current)
	for i = shown + 1, #rows do
		rows[i].Frame.Visible = false
	end
	for _, row in rows do
		row.Name.TextTransparency = if tab == "Dex" then row.Name.TextTransparency else 0
	end
	achievementsTab.BackgroundColor3 = if tab == "Achievements" then UiBuild.ACCENT else UiBuild.BUTTON
	dexTab.BackgroundColor3 = if tab == "Dex" then UiBuild.ACCENT else UiBuild.BUTTON
	openButton:SetAttribute("Ready", ready)
	UiBuild.setTexts(gui, { OpenButton = if ready then "UI.Achievements.OpenReady" else "UI.Achievements.Open" })
end

local function onState(payload: any)
	if
		type(payload) ~= "table"
		or type(payload.Values) ~= "table"
		or type(payload.Claimed) ~= "table"
		or type(payload.Owned) ~= "table"
		or type(payload.Seen) ~= "table"
	then
		return
	end
	local old = state
	local new = payload :: State
	if old and #new.Claimed > #old.Claimed then
		Sfx.Play("DailyReward")
	end
	state = new
	render()
end

local function updateRole()
	local lobby = ReplicatedStorage:GetAttribute("ServerRole") ~= "Run"
	gui.Enabled = lobby
	if not lobby then
		frame.Visible = false
	end
end

local function bind()
	gui = UiBuild.screen("AchievementsGui", SPEC, placeholder)
	frame = UiBuild.get(gui, "AchievementsFrame")
	openButton = UiBuild.get(gui, "OpenButton")
	countLabel = UiBuild.get(gui, "AchievementsFrame/CountLabel")
	listFrame = UiBuild.get(gui, "AchievementsFrame/ListFrame")
	achievementsTab = UiBuild.get(gui, "AchievementsFrame/AchievementsTab")
	dexTab = UiBuild.get(gui, "AchievementsFrame/DexTab")
	local template = listFrame:FindFirstChild("RowTemplate")
	if template and template:IsA("GuiObject") then
		local missing = UiBuild.missing(template, ROW_SPEC)
		if #missing == 0 then
			template.Visible = false
			rowTemplate = template
		else
			warn(
				`[UI] AchievementsGui RowTemplate eksik: {table.concat(missing, ", ")}. Yer tutucu satır kullanılıyor.`
			)
		end
	end
	UiBuild.setTexts(gui, {
		OpenButton = "UI.Achievements.Open",
		["AchievementsFrame/TitleLabel"] = "UI.Achievements.Title",
		["AchievementsFrame/AchievementsTab"] = "UI.Achievements.Tab",
		["AchievementsFrame/DexTab"] = "UI.Dex.Tab",
		["AchievementsFrame/CloseButton"] = "UI.Gacha.Close",
	})
	local closeButton = UiBuild.get(gui, "AchievementsFrame/CloseButton") :: GuiButton
	openButton.Activated:Connect(function()
		frame.Visible = not frame.Visible
	end)
	closeButton.Activated:Connect(function()
		frame.Visible = false
	end)
	achievementsTab.Activated:Connect(function()
		tab = "Achievements"
		render()
	end)
	dexTab.Activated:Connect(function()
		tab = "Dex"
		render()
	end)
end

-- Test için: ekranın görünen hali.
function AchievementController.GetState(_self: typeof(AchievementController), which: string?): { [string]: any }
	if which == "Dex" or which == "Achievements" then
		tab = which
		render()
	end
	local lines = {}
	for _, row in rows do
		if row.Frame.Visible then
			local claimText = if row.Claim.Visible and row.Claim:IsA("TextButton") then ` [{row.Claim.Text}]` else ""
			table.insert(lines, `{row.Name.Text}: {row.Progress.Text}{claimText}`)
		end
	end
	return {
		Open = if openButton:IsA("TextButton") then openButton.Text else "",
		Count = countLabel.Text,
		Rows = lines,
	}
end

function AchievementController:Init()
	bind()
	Remotes.AchievementState.OnClientEvent:Connect(onState)
	Text.OnChanged(render)
	ReplicatedStorage:GetAttributeChangedSignal("ServerRole"):Connect(updateRole)
	updateRole()
end

function AchievementController:Start() end

return AchievementController
