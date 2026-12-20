--!strict
-- Günlük ödül ve görevler ekranı (iş planı F3-10, lobide). Sözleşme (docs/UI-sozlesmesi.md):
--   DailyGui > OpenButton, DailyFrame > TitleLabel, StreakLabel, ClaimButton, QuestsFrame,
--   ResetLabel, CloseButton
--     QuestsFrame'de "QuestTemplate" (GuiObject: NameLabel, ProgressLabel, ClaimButton) varsa her
--     görev için kopyalanır; yoksa yer tutucu satır çizilir.
-- Durum sunucudan DailyState ile gelir; istemci sadece istek gönderir. Sıfırlanma geri sayımı
-- sunucu saatiyle (workspace:GetServerTimeNow) ve sadece ekran açıkken, saniyede bir güncellenir.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local Types = require(ReplicatedStorage.Shared.Types)
local LobbyZones = require(script.Parent.Parent.Util.LobbyZones)
local Sfx = require(script.Parent.Parent.Util.Sfx)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)

local make, label, button = UiBuild.make, UiBuild.label, UiBuild.button

local SPEC: UiBuild.Spec = {
	OpenButton = "GuiButton",
	DailyFrame = "GuiObject",
	["DailyFrame/TitleLabel"] = "TextLabel",
	["DailyFrame/StreakLabel"] = "TextLabel",
	["DailyFrame/ClaimButton"] = "GuiButton",
	["DailyFrame/QuestsFrame"] = "GuiObject",
	["DailyFrame/ResetLabel"] = "TextLabel",
	["DailyFrame/CloseButton"] = "GuiButton",
}
local ROW_SPEC: UiBuild.Spec = {
	NameLabel = "TextLabel",
	ProgressLabel = "TextLabel",
	ClaimButton = "GuiButton",
}

type QuestState = { Id: string, Progress: number, Claimed: boolean }
type State = { LoginClaimed: boolean, Streak: number, Quests: { QuestState }, ResetAt: number }
type Row = { Frame: GuiObject, Name: TextLabel, Progress: TextLabel, Claim: GuiButton }

local DailyController = {}

local state: State? = nil
local gui: ScreenGui
local frame: GuiObject
local openButton: GuiButton
local streakLabel: TextLabel
local claimButton: GuiButton
local questsFrame: GuiObject
local resetLabel: TextLabel
local rowTemplate: GuiObject? = nil
local rows: { Row } = {}

local questById: { [string]: Types.DailyQuest } = {}
for _, quest in Config.Daily.Quests do
	questById[quest.Id] = quest
end

local function placeholder(screen: ScreenGui)
	local menuButton = button("OpenButton", screen, "", {
		BackgroundColor3 = Color3.fromRGB(40, 140, 90),
	})
	UiBuild.menuSlot(menuButton, 7)
	local panel = make("Frame", {
		Name = "DailyFrame",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(460, 400),
		BackgroundColor3 = UiBuild.PANEL,
		BackgroundTransparency = 0.1,
		Visible = false,
	}, screen) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 10) }, panel)
	UiBuild.fitPanel(panel)
	label("TitleLabel", panel, { Position = UDim2.fromOffset(10, 8), Size = UDim2.new(1, -20, 0, 32) })
	label("StreakLabel", panel, {
		Position = UDim2.fromOffset(16, 48),
		Size = UDim2.new(1, -150, 0, 44),
		TextScaled = false,
		TextSize = 15,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		Font = Enum.Font.Gotham,
	})
	button("ClaimButton", panel, "", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 52),
		Size = UDim2.fromOffset(120, 36),
		BackgroundColor3 = Color3.fromRGB(40, 140, 90),
	})
	local list = make("Frame", {
		Name = "QuestsFrame",
		Position = UDim2.fromOffset(16, 106),
		Size = UDim2.new(1, -32, 0, 200),
		BackgroundTransparency = 1,
	}, panel)
	make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, list)
	label("ResetLabel", panel, {
		Position = UDim2.new(0, 16, 1, -86),
		Size = UDim2.new(1, -32, 0, 22),
		TextScaled = false,
		TextSize = 14,
		Font = Enum.Font.Gotham,
		TextColor3 = Color3.fromRGB(190, 190, 210),
	})
	button("CloseButton", panel, "", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -10),
		Size = UDim2.fromOffset(140, 34),
	})
end

local function placeholderRow(): GuiObject
	local row = make("Frame", {
		Size = UDim2.new(1, 0, 0, 58),
		BackgroundColor3 = UiBuild.BUTTON,
		BackgroundTransparency = 0.3,
	}) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 8) }, row)
	label("NameLabel", row, {
		Position = UDim2.fromOffset(10, 6),
		Size = UDim2.new(1, -130, 0, 24),
		TextScaled = false,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	label("ProgressLabel", row, {
		Position = UDim2.fromOffset(10, 30),
		Size = UDim2.new(1, -130, 0, 22),
		TextScaled = false,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		Font = Enum.Font.Gotham,
		TextColor3 = Color3.fromRGB(200, 200, 220),
	})
	button("ClaimButton", row, "", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(100, 34),
		BackgroundColor3 = Color3.fromRGB(40, 140, 90),
	})
	return row
end

local rewardText = UiBuild.rewardText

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

local function formatTime(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	return string.format("%02d:%02d:%02d", s // 3600, s // 60 % 60, s % 60)
end

local function updateReset()
	if state then
		resetLabel.Text = Text.Format("UI.Daily.Reset", formatTime(state.ResetAt - workspace:GetServerTimeNow()))
	end
end

local function getRow(index: number): Row
	local row = rows[index]
	if row then
		return row
	end
	local rowFrame = if rowTemplate then rowTemplate:Clone() else placeholderRow()
	rowFrame.Name = `Quest{index}`
	rowFrame.Visible = true
	rowFrame.LayoutOrder = index
	rowFrame.Parent = questsFrame
	local created: Row = {
		Frame = rowFrame,
		Name = UiBuild.get(rowFrame, "NameLabel"),
		Progress = UiBuild.get(rowFrame, "ProgressLabel"),
		Claim = UiBuild.get(rowFrame, "ClaimButton"),
	}
	created.Claim.Activated:Connect(function()
		Remotes.DailyRequest:FireServer("ClaimQuest", index)
	end)
	rows[index] = created
	return created
end

local function render()
	local current = state
	if current == nil then
		return
	end
	local rewards = Config.Daily.LoginRewards
	local reward = rewards[(current.Streak - 1) % #rewards + 1]
	streakLabel.Text = Text.Format("UI.Daily.Streak", current.Streak, rewardText(reward))
	setButton(
		claimButton,
		if current.LoginClaimed then "UI.Daily.Claimed" else "UI.Daily.Claim",
		not current.LoginClaimed
	)
	local ready = not current.LoginClaimed
	for index, quest in current.Quests do
		local config = questById[quest.Id]
		local row = getRow(index)
		row.Frame.Visible = config ~= nil
		if config then
			row.Name.Text = Text.Format(`Quest.{config.Kind}`, config.Target)
			row.Progress.Text =
				`{Text.Format("UI.Daily.Progress", quest.Progress, config.Target)}  ·  {rewardText(config.Reward)}`
			local done = quest.Progress >= config.Target
			setButton(
				row.Claim,
				if quest.Claimed then "UI.Daily.Claimed" else "UI.Daily.Claim",
				done and not quest.Claimed
			)
			ready = ready or (done and not quest.Claimed)
		end
	end
	for index = #current.Quests + 1, #rows do
		rows[index].Frame.Visible = false
	end
	UiBuild.setTexts(gui, { OpenButton = if ready then "UI.Daily.OpenReady" else "UI.Daily.Open" })
	updateReset()
end

-- Az önce bir ödül alındı mı (giriş ödülü ya da görev).
local function claimedNow(old: State, new: State): boolean
	if new.LoginClaimed and not old.LoginClaimed then
		return true
	end
	for index, quest in new.Quests do
		local before = old.Quests[index]
		if quest.Claimed and before and before.Id == quest.Id and not before.Claimed then
			return true
		end
	end
	return false
end

local function onState(payload: any)
	if type(payload) ~= "table" or type(payload.Quests) ~= "table" or type(payload.Streak) ~= "number" then
		return
	end
	local old = state
	local new: State = {
		LoginClaimed = payload.LoginClaimed == true,
		Streak = payload.Streak,
		Quests = payload.Quests,
		ResetAt = tonumber(payload.ResetAt) or 0,
	}
	if old and claimedNow(old, new) then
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
	gui = UiBuild.screen("DailyGui", SPEC, placeholder)
	frame = UiBuild.get(gui, "DailyFrame")
	openButton = UiBuild.get(gui, "OpenButton")
	streakLabel = UiBuild.get(gui, "DailyFrame/StreakLabel")
	claimButton = UiBuild.get(gui, "DailyFrame/ClaimButton")
	questsFrame = UiBuild.get(gui, "DailyFrame/QuestsFrame")
	resetLabel = UiBuild.get(gui, "DailyFrame/ResetLabel")
	local template = questsFrame:FindFirstChild("QuestTemplate")
	if template and template:IsA("GuiObject") then
		local missing = UiBuild.missing(template, ROW_SPEC)
		if #missing == 0 then
			template.Visible = false
			rowTemplate = template
		else
			warn(`[UI] DailyGui QuestTemplate eksik: {table.concat(missing, ", ")}. Yer tutucu satır kullanılıyor.`)
		end
	end
	UiBuild.setTexts(gui, {
		OpenButton = "UI.Daily.Open",
		["DailyFrame/TitleLabel"] = "UI.Daily.Title",
		["DailyFrame/CloseButton"] = "UI.Gacha.Close",
	})
	local closeButton = UiBuild.get(gui, "DailyFrame/CloseButton") :: GuiButton
	openButton.Activated:Connect(function()
		frame.Visible = not frame.Visible
	end)
	-- Lobide Ödül Köşesi'ne girince de açılır (Config/Lobby Zones).
	LobbyZones.watch("zone_rewards", frame)
	closeButton.Activated:Connect(function()
		frame.Visible = false
	end)
	claimButton.Activated:Connect(function()
		Remotes.DailyRequest:FireServer("ClaimLogin")
	end)
end

-- Test için: ekranın görünen hali.
function DailyController.GetState(_self: typeof(DailyController)): { [string]: any }
	local lines = {}
	for _, row in rows do
		if row.Frame.Visible then
			local claimText = if row.Claim:IsA("TextButton") then row.Claim.Text else ""
			table.insert(lines, `{row.Name.Text} [{row.Progress.Text}] {claimText}`)
		end
	end
	return {
		Open = if openButton:IsA("TextButton") then openButton.Text else "",
		Streak = streakLabel.Text,
		Claim = if claimButton:IsA("TextButton") then claimButton.Text else "",
		Quests = table.concat(lines, " | "),
		Reset = resetLabel.Text,
	}
end

function DailyController:Init()
	bind()
	Remotes.DailyState.OnClientEvent:Connect(onState)
	Text.OnChanged(render)
	ReplicatedStorage:GetAttributeChangedSignal("ServerRole"):Connect(updateRole)
	updateRole()
	-- Geri sayım: sadece ekran açıkken, saniyede bir.
	task.spawn(function()
		while true do
			task.wait(1)
			if frame.Visible then
				updateReset()
			end
		end
	end)
end

function DailyController:Start() end

return DailyController
