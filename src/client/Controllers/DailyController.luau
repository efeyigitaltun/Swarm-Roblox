--!strict
-- Günlük ödül ve görevler penceresi (iş planı F3-10, lobide). Parçalar (docs/UI-sozlesmesi.md):
--   DailyGui > OpenButton, DailyFrame > ScreenFrame > DailyTab, CodesTab, CodesPage (Util/CodesView), DailyPage > Day_1.. (DayLabel, RewardLabel, WaitFrame, ClaimButton), Quest1..
--   (NameLabel, ProgressBar, ClaimButton), ResetLabel, CloseButton
-- Durum sunucudan DailyState ile gelir; istemci sadece istek gönderir. Sıfırlanma geri sayımı
-- sunucu saatiyle (workspace:GetServerTimeNow) ve sadece ekran açıkken, saniyede bir güncellenir.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local Types = require(ReplicatedStorage.Shared.Types)
local CodesView = require(script.Parent.Parent.Util.CodesView)
local DesignKit = require(script.Parent.Parent.Util.DesignKit)
local FullScreen = require(script.Parent.Parent.Util.FullScreen)
local LobbyMenu = require(script.Parent.Parent.Util.LobbyMenu)
local LobbyZones = require(script.Parent.Parent.Util.LobbyZones)
local Sfx = require(script.Parent.Parent.Util.Sfx)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)

type QuestState = { Id: string, Progress: number, Claimed: boolean }
type State = { LoginClaimed: boolean, Streak: number, Quests: { QuestState }, ResetAt: number }
type Row = {
	Tile: DesignKit.Tile,
	Icon: ImageLabel,
	Name: TextLabel,
	Bar: DesignKit.Bar,
	RewardIcon: ImageLabel,
	RewardLabel: TextLabel,
	Claim: TextButton,
	Kind: string?,
}
type Day = {
	Tile: DesignKit.Tile,
	Scale: UIScale,
	Title: TextLabel,
	Reward: TextLabel,
	Extra: TextLabel?, -- son günün ikinci ödülü
	Wait: Frame,
	WaitLabel: TextLabel,
	Claim: TextButton,
	Tick: ImageLabel,
	Today: Frame,
}

local DailyController = {}

local localPlayer = Players.LocalPlayer :: Player
local state: State? = nil
local kit = DesignKit.new(1.18)
local text = kit.text
local gui: ScreenGui
local view: DesignKit.Screen
local openButton: TextButton
local goldLabel: TextLabel
local streakLabel: TextLabel
local questsTitle: TextLabel
local resetLabel: TextLabel
local resetTime: TextLabel
local tab: "Daily" | "Codes" = "Daily"
local dailyTab: TextButton
local codesTab: TextButton
local dailyTabLabel: TextLabel
local codesTabLabel: TextLabel
local dailyPage: Frame
local codes: CodesView.View
local streakFrame: Frame
local days: { Day } = {}
local rows: { Row } = {}

-- Görsel sabitler (tasarım pikseli).
local WHITE = Color3.new(1, 1, 1)
local BRIGHT = Color3.fromRGB(255, 243, 107)
local DAY_X, DAY_Y, DAY_W, DAY_H, DAY_STEP, LAST_W = 90, 206, 204, 330, 222, 408
local DAY_COLORS = { "Gold", "Gold", "Blue", "Teal", "Indigo", "Orange", "Purple" }
local QUEST_W, QUEST_H, QUEST_STEP = 560, 266, 590
local BIG_GOLD = 200 -- bu kadar ve üstü altın kese olarak çizilir
local TODAY_SCALE = 1.1
local QUESTS: { [string]: { Icon: string, Color: string } } = {
	Kills = { Icon = "ui_run_kills", Color = "Red" },
	Runs = { Icon = "ui_i_runs", Color = "Green" },
	RunMinutes = { Icon = "ui_run_time", Color = "Teal" },
	OpenChests = { Icon = "ui_chest_epic", Color = "Purple" },
	SoulRolls = { Icon = "ui_i_soul", Color = "Pink" },
}

local questById: { [string]: Types.DailyQuest } = {}
for _, quest in Config.Daily.Quests do
	questById[quest.Id] = quest
end

local function icon(parent: Instance, key: string, x: number, y: number, size: number): ImageLabel
	local object = DesignKit.image(parent, key, x, y, size)
	object.BackgroundTransparency = 1
	object.ScaleType = Enum.ScaleType.Fit
	object.ZIndex = 2
	return object
end

local function tickIcon(parent: Instance, w: number, h: number): ImageLabel
	local tick = icon(parent, "ui_i_tick", w / 2 - 48, h / 2 - 48, 96)
	tick.ZIndex = 7
	return tick
end

local function buildDay(panel: Instance, index: number, count: number, reward: Types.DailyReward): Day
	-- Son gün (büyük ödül) iki kart genişliğinde ve altın çerçeveli.
	local last = index == count
	local w = if last then LAST_W else DAY_W
	local color = DAY_COLORS[(index - 1) % #DAY_COLORS + 1]
	local ink = DesignKit.TILE_COLORS[color].Ink
	local tile = kit.tile(panel, `Day_{index}`, color, DAY_X + (index - 1) * DAY_STEP, DAY_Y, w, DAY_H)
	local card = tile.Frame
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromOffset(DAY_X + (index - 1) * DAY_STEP + w / 2, DAY_Y + DAY_H / 2)
	kit.sparkle(card, w * 0.88, 130, 26)
	kit.sparkle(card, w * 0.14, 190, 18)
	local parts = DesignKit.rewardParts(reward)
	local title: TextLabel, value: TextLabel
	local extra: TextLabel? = nil
	if last then
		local frame = DesignKit.frame(card, "GoldFrame", -6, -6, w + 12, DAY_H + 12)
		kit.border(frame, DesignKit.ACTIVE, 4, 31)
		for order, part in parts do
			local chest = string.find(part.Image, "chest") ~= nil
			local glyph =
				icon(card, part.Image, if chest then 2 else 206, if chest then -6 else 96, if chest then 230 else 150)
			glyph.Rotation = if chest then 0 else 8
			glyph.LayoutOrder = order
		end
		title = text(card, "DayLabel", w - 22, 40, 38, { Align = "Right", Width = 170, Color = BRIGHT, Ink = ink })
		value = text(card, "RewardLabel", 22, 246, 28, { Align = "Left", Width = 250, Ink = ink })
		extra = text(card, "ExtraLabel", 22, 284, 28, { Align = "Left", Width = 220, Color = BRIGHT, Ink = ink })
	else
		local part = parts[1]
		if part then
			local pile = part.Image == "ui_i_gold" and part.Count >= BIG_GOLD
			local small = part.Image == "ui_i_gold" and not pile
			local size = if small then 116 else 150
			icon(card, if pile then "ui_i_goldpile" else part.Image, (w - size) / 2, if small then 82 else 62, size)
		end
		title = text(card, "DayLabel", w / 2, 32, 30, { Width = w - 20, Ink = ink })
		value = text(card, "RewardLabel", w / 2, 236, 34, { Width = w - 22, Ink = ink })
	end
	local wait =
		DesignKit.frame(card, "WaitFrame", if last then w - 160 else 18, DAY_H - 60, if last then 142 else w - 36, 42)
	wait.BackgroundColor3 = ink
	wait.BackgroundTransparency = 0.18
	wait.ZIndex = 3
	UiBuild.make("UICorner", { CornerRadius = UDim.new(0, 13) }, wait)
	local claim = kit.gloss(card, "ClaimButton", "Green", 14, DAY_H - 76, w - 28, 62, 32)
	claim.ZIndex = 5
	claim.Activated:Connect(function()
		if state and not state.LoginClaimed then
			Remotes.DailyRequest:FireServer("ClaimLogin")
		end
	end)
	local today = DesignKit.frame(card, "TodayFrame", -8, -8, w + 16, DAY_H + 16)
	kit.border(today, WHITE, 6, 33)
	return {
		Tile = tile,
		Scale = UiBuild.make("UIScale", {}, card) :: UIScale,
		Title = title,
		Reward = value,
		Extra = extra,
		Wait = wait,
		WaitLabel = text(
			wait,
			"WaitLabel",
			wait.Size.X.Offset / 2,
			21,
			18,
			{ Width = wait.Size.X.Offset - 8, Clean = true }
		),
		Claim = claim,
		Tick = tickIcon(card, w, DAY_H),
		Today = today,
	}
end

local function buildRow(panel: Instance, index: number): Row
	local tile = kit.tile(panel, `Quest{index}`, "Red", 90 + (index - 1) * QUEST_STEP, 664, QUEST_W, QUEST_H)
	local card = tile.Frame
	for _, star in { { 0.9, 0.42, 26 }, { 0.5, 0.68, 18 }, { 0.86, 0.66, 16 } } do
		kit.sparkle(card, star[1] * QUEST_W, star[2] * QUEST_H, star[3])
	end
	local name = text(card, "NameLabel", 190, 60, 28, { Align = "Left", Width = 350, Lines = 2 })
	name.TextYAlignment = Enum.TextYAlignment.Center
	local row: Row = {
		Tile = tile,
		Icon = icon(card, "ui_run_kills", 8, -30, 176),
		Name = name,
		Bar = kit.meter(card, "ProgressBar", "Red", 18, QUEST_H - 68, QUEST_W - 36, 50, 22),
		RewardIcon = icon(card, "ui_i_gold", 190, 112, 46),
		RewardLabel = text(card, "RewardLabel", 246, 136, 34, { Align = "Left", Width = 290, Color = BRIGHT }),
		Claim = kit.gloss(card, "ClaimButton", "Green", 16, QUEST_H - 78, QUEST_W - 32, 62, 32, "ui_g_check", true),
		Kind = nil,
	}
	row.Claim.Activated:Connect(function()
		Remotes.DailyRequest:FireServer("ClaimQuest", index)
	end)
	return row
end

local function build(screen: ScreenGui)
	view = kit.screen(screen, "DailyFrame")
	goldLabel = kit.coin(view, "Gold", "ui_i_gold")
	dailyTab, dailyTabLabel = kit.tab(view, "DailyTab", true)
	codesTab, codesTabLabel = kit.tab(view, "CodesTab", false)
	dailyPage = DesignKit.frame(view.Panel, "DailyPage", 0, 0, 1920, 1080)
	codes = CodesView.new(kit, view.Panel)
	local panel = dailyPage
	local streak = kit.slate(view.Header, "StreakFrame", 0, 0, 0, 50, 14)
	streak.AutomaticSize = Enum.AutomaticSize.X
	streak.LayoutOrder = 10 -- sekmelerden sonra
	streakFrame = streak
	UiBuild.make("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 18) }, streak)
	UiBuild.make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 10),
	}, streak)
	icon(streak, "ui_i_calendar", 0, 0, 38)
	streakLabel = text(streak, "StreakLabel", 0, 0, 21, { Flow = true, Clean = true })
	streakLabel.LayoutOrder = 2
	local rewards = Config.Daily.LoginRewards
	for index, reward in rewards do
		days[index] = buildDay(panel, index, #rewards, reward)
	end
	questsTitle = text(panel, "QuestsTitleLabel", 90, 598, 32, { Align = "Left", Width = 600, Clean = true })
	resetTime = text(panel, "ResetTimeLabel", 1830, 598, 22, { Align = "Right", Width = 112, Clean = true })
	resetLabel = text(panel, "ResetLabel", 1706, 598, 22, {
		Align = "Right",
		Width = 260,
		Clean = true,
		Color = DesignKit.LILAC,
	})
	icon(panel, "ui_run_time", 1460, 582, 32).Name = "ResetIcon"
	for index = 1, Config.Daily.QuestsPerDay do
		rows[index] = buildRow(panel, index)
	end
	kit.follow(screen)
end

local function formatTime(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	return string.format("%02d:%02d:%02d", s // 3600, s // 60 % 60, s % 60)
end

local function updateReset()
	if state then
		resetTime.Text = formatTime(state.ResetAt - workspace:GetServerTimeNow())
	end
end

local function renderDays(current: State)
	local today = (current.Streak - 1) % #days + 1
	for index, day in days do
		local taken = index < today or (index == today and current.LoginClaimed)
		local now = index == today and not taken
		local parts = DesignKit.rewardParts(Config.Daily.LoginRewards[index])
		-- Son günde önce sandık, altında "+ 2 Bilet" yazar.
		table.sort(parts, function(a, b)
			return string.find(a.Image, "chest") ~= nil and string.find(b.Image, "chest") == nil
		end)
		day.Title.Text = Text.Format("UI.Daily.Day", index)
		day.Reward.Text = if parts[1] then DesignKit.rewardText(parts[1]) else ""
		if day.Extra then
			day.Extra.Text = if parts[2] then Text.Format("UI.Reward.More", DesignKit.rewardText(parts[2])) else ""
		end
		day.Tile.Shade.Visible = taken
		day.Tick.Visible = taken
		day.Today.Visible = now
		if not day.Extra then
			day.Reward.Position = UDim2.fromOffset(DAY_W / 2, if now then 222 else 236)
		end
		day.Scale.Scale = if now then TODAY_SCALE else 1
		day.Tile.Frame.ZIndex = if now then 3 else 1
		day.Claim.Visible = now
		day.Claim.Text = Text.Get("UI.Daily.Claim")
		local ahead = index - today
		day.Wait.Visible = ahead > 0
		day.WaitLabel.Text = if ahead == 1 then Text.Get("UI.Daily.Tomorrow") else Text.Format("UI.Daily.InDays", ahead)
	end
end

local function renderRow(row: Row, quest: QuestState, config: Types.DailyQuest)
	local done = quest.Progress >= config.Target
	local progress = math.min(quest.Progress, config.Target)
	local look = QUESTS[config.Kind] or QUESTS.Kills
	local ink = DesignKit.TILE_COLORS[look.Color].Ink
	if row.Kind ~= config.Kind then
		row.Kind = config.Kind
		DesignKit.setTile(row.Tile, look.Color)
		DesignKit.setImage(row.Icon, look.Icon)
		row.Icon.BackgroundTransparency = 1
		row.Bar.Frame.BackgroundColor3 = ink
		for _, label in { row.Name, row.RewardLabel, row.Bar.Label } do
			local stroke = label:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Color = ink
			end
		end
	end
	row.Name.Text = Text.Format(`Quest.{config.Kind}`, config.Target)
	row.Bar.Label.Text = `{DesignKit.number(progress)} / {DesignKit.number(config.Target)}`
	DesignKit.setBar(row.Bar, progress / config.Target)
	row.Bar.Frame.Visible = not done
	local part = DesignKit.rewardParts(config.Reward)[1]
	if part then
		DesignKit.setImage(row.RewardIcon, part.Image)
		row.RewardIcon.BackgroundTransparency = 1
		row.RewardLabel.Text = DesignKit.rewardText(part)
	end
	row.Claim.Visible = done
	DesignKit.setClaim(row.Claim, quest.Claimed)
	row.Claim.Text = Text.Get(if quest.Claimed then "UI.Daily.Claimed" else "UI.Daily.Claim")
end

local function renderTab()
	local daily = tab == "Daily"
	DesignKit.setTab(dailyTab, daily)
	DesignKit.setTab(codesTab, not daily)
	dailyPage.Visible = daily
	streakFrame.Visible = daily
	codes.Page.Visible = not daily
end

local function render()
	view.Title.Text = Text.Get("UI.Daily.Short")
	dailyTabLabel.Text = Text.Get("UI.Daily.Tab")
	codesTabLabel.Text = Text.Get("UI.Codes.Tab")
	codes.Render()
	goldLabel.Text = DesignKit.number(tonumber(localPlayer:GetAttribute("Gold")) or 0)
	questsTitle.Text = Text.Get("UI.Daily.Quests")
	resetLabel.Text = Text.Get("UI.Daily.NewQuests")
	local current = state
	if current == nil then
		return
	end
	streakLabel.Text = Text.Format("UI.Daily.Streak", current.Streak)
	renderDays(current)
	local ready = not current.LoginClaimed
	for index, row in rows do
		local quest = current.Quests[index]
		local config = quest and questById[quest.Id]
		row.Tile.Frame.Visible = config ~= nil
		if quest and config then
			renderRow(row, quest, config)
			ready = ready or (quest.Progress >= config.Target and not quest.Claimed)
		end
	end
	openButton:SetAttribute("Ready", ready)
	UiBuild.setText(openButton, if ready then "UI.Daily.OpenReady" else "UI.Daily.Open")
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
		view.Root.Visible = false
	end
end

local function bind()
	gui = UiBuild.screen("DailyGui", {}, function(screen)
		openButton = LobbyMenu.button(screen, "Daily")
		build(screen)
	end)
	FullScreen.Bind(gui, view.Root)
	dailyTab.Activated:Connect(function()
		tab = "Daily"
		renderTab()
	end)
	codesTab.Activated:Connect(function()
		tab = "Codes"
		renderTab()
	end)
	renderTab()
	openButton.Activated:Connect(function()
		view.Root.Visible = true
	end)
	-- Lobide Ödül Köşesi'ne girince de açılır (Config/Lobby Zones).
	LobbyZones.watch("zone_rewards", view.Root, true)
	view.Close.Activated:Connect(function()
		view.Root.Visible = false
	end)
end

-- Test için: ekranın görünen hali.
function DailyController.GetState(_self: typeof(DailyController)): { [string]: any }
	local lines = {}
	for _, row in rows do
		if row.Tile.Frame.Visible then
			table.insert(lines, `{row.Name.Text} [{row.Bar.Label.Text} · {row.RewardLabel.Text}] {row.Claim.Text}`)
		end
	end
	return {
		Open = openButton.Text,
		Streak = streakLabel.Text,
		Quests = table.concat(lines, " | "),
		Reset = resetTime.Text,
	}
end

function DailyController:Init()
	bind()
	render()
	Remotes.DailyState.OnClientEvent:Connect(onState)
	Text.OnChanged(render)
	localPlayer:GetAttributeChangedSignal("Gold"):Connect(render)
	ReplicatedStorage:GetAttributeChangedSignal("ServerRole"):Connect(updateRole)
	updateRole()
	-- Geri sayım: sadece ekran açıkken, saniyede bir.
	task.spawn(function()
		while true do
			task.wait(1)
			if view.Root.Visible then
				updateReset()
			end
		end
	end)
end

function DailyController:Start() end

return DailyController
