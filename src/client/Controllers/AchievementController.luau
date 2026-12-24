--!strict
-- Başarımlar ve Soul Rehberi penceresi (iş planı F4-3, lobide). Parçalar (docs/UI-sozlesmesi.md):
--   AchievementsGui > OpenButton, AchievementsFrame > ScreenFrame > AchievementsTab, DexTab, AchievementsList > Row_1..
--   (NameLabel, HintLabel, ProgressBar, ClaimButton), DexList > <Soul ID'si>, DetailFrame (seçili Soul), CloseButton
-- Durum sunucudan AchievementState ile gelir; istemci sadece ("Claim", başarım ID'si) gönderir.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local Types = require(ReplicatedStorage.Shared.Types)
local DesignKit = require(script.Parent.Parent.Util.DesignKit)
local FullScreen = require(script.Parent.Parent.Util.FullScreen)
local LobbyMenu = require(script.Parent.Parent.Util.LobbyMenu)
local Sfx = require(script.Parent.Parent.Util.Sfx)
local SoulDetail = require(script.Parent.Parent.Util.SoulDetail)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)

type State = {
	Values: { [string]: number },
	Claimed: { string },
	Owned: { [string]: number },
	Seen: { string },
}
type Row = {
	Tile: DesignKit.Tile,
	Icon: ImageLabel,
	Name: TextLabel,
	Hint: TextLabel,
	Bar: DesignKit.Bar,
	RewardIcon: ImageLabel,
	RewardLabel: TextLabel,
	Claim: TextButton,
	Ready: Frame, -- alınabilir kartın beyaz çerçevesi
	Id: string?,
}
type SoulCell = {
	Button: TextButton,
	Tile: DesignKit.Tile,
	Icon: ImageLabel,
	Unknown: TextLabel,
	Foot: Frame,
	Check: ImageLabel,
	State: TextLabel,
	Select: Frame,
}
type Detail = {
	Rays: ImageLabel,
	Disc: ImageLabel,
	Icon: ImageLabel,
	Name: TextLabel,
	Rarity: Frame,
	RarityLabel: TextLabel,
	State: TextLabel,
	Rows: { SoulDetail.Row },
	Hidden: TextLabel,
}

local AchievementController = {}

local RARITY_ORDER = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" }

local localPlayer = Players.LocalPlayer :: Player
local state: State? = nil
local tab: "Achievements" | "Dex" = "Achievements"
local kit = DesignKit.new(1.18)
local text = kit.text
local gui: ScreenGui
local view: DesignKit.Screen
local openButton: TextButton
local goldLabel: TextLabel
local countFrame: Frame
local countLabel: TextLabel
local achievementsList: ScrollingFrame
local dexFrame: Frame
local achievementsTab: TextButton
local dexTab: TextButton
local achievementsTabLabel: TextLabel
local dexTabLabel: TextLabel
local dexCounts: { TextLabel } = {}
local detail: Detail
local rows: { Row } = {}
local cells: { [string]: SoulCell } = {}
local souls: { Types.SoulConfig } = {}
local selected: string? = nil
local renderDetail: () -> ()

-- Görsel sabitler (tasarım pikseli).
local WHITE = Color3.new(1, 1, 1)
local BRIGHT = Color3.fromRGB(255, 243, 107)
local CARD_W, CARD_H, CARD_STEP_X, CARD_STEP_Y, CARD_COLUMNS = 420, 222, 440, 262, 4
local CELL_W, CELL_H, CELL_STEP_X, CELL_STEP_Y, CELL_COLUMNS = 112, 142, 128, 178, 9
local EDGE_X, EDGE_Y = 30, 40 -- listenin iç payı: karttan taşan simge ve çerçeve kenarda kesilmesin
local KINDS: { [string]: { Icon: string, Color: string } } = {
	Kills = { Icon = "ui_run_kills", Color = "Red" },
	RunMinutes = { Icon = "ui_run_time", Color = "Teal" },
	EndlessWave = { Icon = "ui_i_moon", Color = "Indigo" },
	OpenChests = { Icon = "ui_chest_legendary", Color = "Gold" },
	Victories = { Icon = "ui_i_boss", Color = "Orange" },
	SoulRolls = { Icon = "ui_soul_i_ticket", Color = "Pink" },
	DifficultiesCleared = { Icon = "ui_i_crown", Color = "Purple" },
	Runs = { Icon = "ui_i_runs", Color = "Green" },
	SoulsOwned = { Icon = "ui_i_soul", Color = "Blue" },
}

local function icon(parent: Instance, key: string, x: number, y: number, size: number): ImageLabel
	local object = DesignKit.image(parent, key, x, y, size)
	object.BackgroundTransparency = 1
	object.ScaleType = Enum.ScaleType.Fit
	object.ZIndex = 2
	return object
end

local function buildList(parent: Instance, name: string, x: number, y: number, w: number, h: number, height: number)
	return UiBuild.make("ScrollingFrame", {
		Name = name,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(x - EDGE_X, y - EDGE_Y),
		Size = UDim2.fromOffset(w + EDGE_X * 2, h + EDGE_Y),
		CanvasSize = UDim2.fromOffset(0, height + EDGE_Y),
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = DesignKit.LILAC,
	}, parent) :: ScrollingFrame
end

local function buildRow(index: number): Row
	local x = EDGE_X + (index - 1) % CARD_COLUMNS * CARD_STEP_X
	local y = EDGE_Y + (index - 1) // CARD_COLUMNS * CARD_STEP_Y
	local tile = kit.tile(achievementsList, `Row_{index}`, "Red", x, y, CARD_W, CARD_H)
	local card = tile.Frame
	for _, star in { { 0.9, 0.5, 22 }, { 0.62, 0.6, 16 }, { 0.06, 0.7, 14 } } do
		kit.sparkle(card, star[1] * CARD_W, star[2] * CARD_H, star[3])
	end
	local ready = DesignKit.frame(card, "ReadyFrame", -7, -7, CARD_W + 14, CARD_H + 14)
	kit.border(ready, WHITE, 5, 32)
	local hint =
		text(card, "HintLabel", 134, 80, 18, { Align = "Left", Width = 272, Lines = 2, Phone = 21, Tight = true })
	hint.TextYAlignment = Enum.TextYAlignment.Top
	local row: Row = {
		Tile = tile,
		Icon = icon(card, "ui_run_kills", 4, -20, 128),
		Name = text(card, "NameLabel", 134, 36, 28, { Align = "Left", Width = 272 }),
		Hint = hint,
		Bar = kit.meter(card, "ProgressBar", "Red", 144, CARD_H - 68, CARD_W - 162, 50, 21),
		RewardIcon = icon(card, "ui_i_gold", 20, CARD_H - 70, 48),
		RewardLabel = text(card, "RewardLabel", 72, CARD_H - 45, 26, { Align = "Left", Width = 68, Color = BRIGHT }),
		Claim = kit.gloss(card, "ClaimButton", "Green", 144, CARD_H - 76, CARD_W - 160, 58, 30, "ui_g_check", true),
		Ready = ready,
		Id = nil,
	}
	row.Claim.Activated:Connect(function()
		if row.Id then
			Remotes.AchievementRequest:FireServer("Claim", row.Id)
		end
	end)
	return row
end

local function buildCell(list: Instance, index: number, soul: Types.SoulConfig): SoulCell
	local x = EDGE_X + (index - 1) % CELL_COLUMNS * CELL_STEP_X
	local y = EDGE_Y + (index - 1) // CELL_COLUMNS * CELL_STEP_Y
	local button = UiBuild.make("TextButton", {
		Name = soul.Id,
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(x + CELL_W / 2, y + CELL_H / 2),
		Size = UDim2.fromOffset(CELL_W, CELL_H),
		Text = "",
	}, list) :: TextButton
	DesignKit.hover(button)
	local tile = kit.tile(button, "TileFrame", soul.Rarity, 0, 0, CELL_W, CELL_H, 20)
	tile.Dots.Visible = false
	local ink = DesignKit.TILE_COLORS[soul.Rarity].Ink
	local select = DesignKit.frame(button, "SelectFrame", -7, -7, CELL_W + 14, CELL_H + 14)
	kit.border(select, WHITE, 5, 26)
	local face = icon(button, "ui_fx_none", -3, -16, 118)
	face.Image = soul.IconAssetId
	face.ZIndex = 7
	local foot = DesignKit.frame(button, "FootFrame", 7, CELL_H - 37, CELL_W - 14, 30)
	foot.BackgroundColor3 = ink
	foot.BackgroundTransparency = 0
	foot.ZIndex = 8
	UiBuild.make("UICorner", { CornerRadius = UDim.new(0, 10) }, foot)
	UiBuild.make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 4),
	}, foot)
	local check = icon(foot, "ui_g_check", 0, 0, 16)
	local label = text(foot, "StateLabel", 0, 0, 15, { Flow = true, Clean = true, Phone = 21, Tight = true })
	label.LayoutOrder = 2
	local unknown = text(button, "UnknownLabel", CELL_W / 2, 58, 46, { Width = 80, Ink = ink })
	unknown.Text = "?"
	unknown.ZIndex = 8
	button.Activated:Connect(function()
		selected = soul.Id
		renderDetail()
	end)
	return {
		Button = button,
		Tile = tile,
		Icon = face,
		Unknown = unknown,
		Foot = foot,
		Check = check,
		State = label,
		Select = select,
	}
end

local function buildDetail(parent: Instance): Detail
	local holder = DesignKit.frame(parent, "DetailFrame", 1290, 150, 540, 870)
	local rays = icon(holder, "ui_fx_burst_soft", -180, -270, 900)
	rays.ZIndex = 0
	rays.ImageTransparency = 0.6
	local tags = DesignKit.frame(holder, "TagsFrame", 0, 426, 540, 42)
	UiBuild.make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 14),
	}, tags)
	local rarity, rarityLabel = kit.tag(tags, "RarityFrame", "Common", 0, 0, 190, 40, 19)
	rarity.LayoutOrder = 1
	local owned = kit.slate(tags, "StateFrame", 0, 0, 190, 40, 12)
	owned.LayoutOrder = 2
	return {
		Rays = rays,
		Disc = DesignKit.image(holder, "ui_fx_disc", 135, 276, 270, 68),
		Icon = icon(holder, "ui_fx_none", 125, 14, 290),
		Name = text(holder, "NameLabel", 270, 388, 42, { Width = 560 }),
		Rarity = rarity,
		RarityLabel = rarityLabel,
		State = text(owned, "StateLabel", 95, 20, 19, { Width = 176, Clean = true }),
		Rows = SoulDetail.build(kit, holder, 0, 490, 540, 100, 18),
		Hidden = text(
			holder,
			"HiddenLabel",
			270,
			560,
			22,
			{ Width = 440, Lines = 4, Clean = true, Color = DesignKit.LILAC }
		),
	}
end

local function build(screen: ScreenGui)
	view = kit.screen(screen, "AchievementsFrame")
	goldLabel = kit.coin(view, "Gold", "ui_i_gold")
	local panel = view.Panel
	achievementsTab, achievementsTabLabel = kit.tab(view, "AchievementsTab", true)
	dexTab, dexTabLabel = kit.tab(view, "DexTab", false)
	countFrame = DesignKit.frame(panel, "CountFrame", 1250, 60, 200, 60)
	icon(countFrame, "ui_lobby_icon_trophy", 0, 2, 56)
	countLabel = text(countFrame, "CountLabel", 64, 30, 28, { Align = "Left", Width = 130, Clean = true })
	for _, soul in Config.Souls do
		table.insert(souls, soul)
	end
	table.sort(souls, function(a: Types.SoulConfig, b: Types.SoulConfig)
		local ra = table.find(RARITY_ORDER, a.Rarity) or 0
		local rb = table.find(RARITY_ORDER, b.Rarity) or 0
		return if ra ~= rb then ra > rb else a.Id < b.Id
	end)
	local count = #Config.Achievements.Achievements
	local cardLines = math.ceil(count / CARD_COLUMNS)
	achievementsList = buildList(panel, "AchievementsList", 90, 196, 1740, 844, cardLines * CARD_STEP_Y)
	dexFrame = DesignKit.frame(panel, "DexFrame", 0, 0, 1920, 1080)
	local dexLines = math.ceil(#souls / CELL_COLUMNS)
	local dexList = buildList(dexFrame, "DexList", 90, 206, CELL_COLUMNS * CELL_STEP_X, 704, dexLines * CELL_STEP_Y)
	for index = 1, count do
		rows[index] = buildRow(index)
	end
	for index, soul in souls do
		cells[soul.Id] = buildCell(dexList, index, soul)
	end
	local colors = { Color3.fromRGB(79, 220, 55), Color3.fromRGB(111, 182, 255), Color3.fromRGB(138, 131, 181) }
	for index, color in colors do
		local x = 90 + (index - 1) * 220
		local dot = DesignKit.frame(dexFrame, "DotFrame", x, 940, 18, 18)
		dot.BackgroundColor3 = color
		dot.BackgroundTransparency = 0
		UiBuild.make("UICorner", { CornerRadius = UDim.new(0, 6) }, dot)
		dexCounts[index] = text(dexFrame, `DexCount_{index}`, x + 28, 949, 22, {
			Align = "Left",
			Width = 180,
			Clean = true,
			Color = DesignKit.LILAC,
		})
	end
	detail = buildDetail(dexFrame)
	kit.follow(screen)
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

local function setInk(label: TextLabel, ink: Color3)
	local stroke = label:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = ink
	end
end

local function renderAchievements(current: State)
	local list = sortedAchievements(current)
	for i, achievement in list do
		local row = rows[i]
		local progress = math.min(current.Values[achievement.Kind] or 0, achievement.Target)
		local claimed = table.find(current.Claimed, achievement.Id) ~= nil
		local done = progress >= achievement.Target
		if row.Id ~= achievement.Id then
			row.Id = achievement.Id
			local look = KINDS[achievement.Kind] or KINDS.Kills
			local ink = DesignKit.TILE_COLORS[look.Color].Ink
			DesignKit.setTile(row.Tile, look.Color)
			DesignKit.setImage(row.Icon, look.Icon)
			row.Icon.BackgroundTransparency = 1
			row.Bar.Frame.BackgroundColor3 = ink
			for _, label in { row.Name, row.Hint, row.RewardLabel, row.Bar.Label } do
				setInk(label, ink)
			end
		end
		row.Ready.Visible = done and not claimed
		row.Tile.Face.BackgroundColor3 = if claimed then Color3.fromRGB(150, 146, 168) else WHITE
		row.Icon.ImageColor3 = if claimed then Color3.fromRGB(200, 196, 214) else WHITE
		row.Name.Text = Text.Get(achievement.NameKey)
		row.Hint.Text = Text.Format(`Achievement.Kind.{achievement.Kind}`, DesignKit.number(achievement.Target))
		row.Bar.Label.Text = `{DesignKit.number(progress)} / {DesignKit.number(achievement.Target)}`
		row.Bar.Frame.Visible = not done
		DesignKit.setBar(row.Bar, progress / achievement.Target)
		local part = DesignKit.rewardParts(achievement.Reward)[1]
		if part then
			DesignKit.setImage(row.RewardIcon, part.Image)
			row.RewardIcon.BackgroundTransparency = 1
			row.RewardLabel.Text = if part.Image == "ui_i_gold"
				then DesignKit.number(part.Count)
				else `x{DesignKit.number(part.Count)}`
		end
		row.Claim.Visible = done
		DesignKit.setClaim(row.Claim, claimed)
		row.Claim.Text = Text.Get(if claimed then "UI.Daily.Claimed" else "UI.Daily.Claim")
	end
	countLabel.Text = `{#current.Claimed}/{#list}`
end

local function soulState(current: State, id: string): "Owned" | "Seen" | "Unknown"
	if current.Owned[id] then
		return "Owned"
	end
	return if table.find(current.Seen, id) then "Seen" else "Unknown"
end

-- Sağdaki seçili Soul. Hiç görülmemiş Soul'un adı ve yetenekleri gizlidir.
function renderDetail()
	local current, id = state, selected
	if current == nil or id == nil then
		return
	end
	local soul = Config.Souls[id]
	local tone = DesignKit.TILE_COLORS[soul.Rarity]
	local kind = soulState(current, id)
	local known = kind ~= "Unknown"
	for cellId, cell in cells do
		cell.Select.Visible = cellId == id
	end
	detail.Rays.ImageColor3 = tone.Top
	detail.Disc.ImageColor3 = tone.Top
	detail.Icon.Image = soul.IconAssetId
	detail.Icon.ImageColor3 = if known then WHITE else Color3.fromRGB(12, 6, 34)
	detail.Name.Text = Text.Get(if known then soul.DisplayNameKey else "UI.Dex.Unknown")
	setInk(detail.Name, tone.Ink)
	DesignKit.setTag(detail.Rarity, soul.Rarity)
	detail.RarityLabel.Text = Text.Get(`Rarity.{soul.Rarity}`)
	local tier = current.Owned[id]
	detail.State.Text = if tier
		then Text.Format("UI.Dex.Tier", tier)
		else Text.Get(if known then "UI.Dex.SeenShort" else "UI.Shop.Odds.Missing")
	detail.Hidden.Visible = not known
	detail.Hidden.Text = Text.Get("UI.Dex.Hidden")
	if known then
		SoulDetail.set(detail.Rows, id)
	else
		for _, row in detail.Rows do
			row.Frame.Visible = false
		end
	end
end

local function renderDex(current: State)
	local counts = { Owned = 0, Seen = 0, Unknown = 0 }
	for _, soul in souls do
		local cell = cells[soul.Id]
		local kind = soulState(current, soul.Id)
		counts[kind] += 1
		-- Hiç görülmemiş Soul'un ikonu karanlıktır.
		cell.Icon.ImageColor3 = if kind == "Unknown" then Color3.fromRGB(8, 4, 24) else WHITE
		cell.Icon.ImageTransparency = if kind == "Owned" then 0 elseif kind == "Seen" then 0.25 else 0.45
		cell.Tile.Shade.Visible = kind ~= "Owned"
		cell.Tile.Shade.BackgroundTransparency = if kind == "Seen" then 0.58 else 0.32
		cell.Unknown.Visible = kind == "Unknown"
		cell.Check.Visible = kind == "Owned"
		cell.Foot.BackgroundColor3 = if kind == "Owned"
			then Color3.fromRGB(31, 154, 51)
			else DesignKit.TILE_COLORS[soul.Rarity].Ink
		cell.State.Text = Text.Get(
			if kind == "Owned" then "UI.Dex.Have" elseif kind == "Seen" then "UI.Dex.SeenShort" else "UI.Dex.Unknown"
		)
	end
	dexCounts[1].Text = Text.Format("UI.Dex.Owned", counts.Owned)
	dexCounts[2].Text = Text.Format("UI.Dex.Seen", counts.Seen)
	dexCounts[3].Text = Text.Format("UI.Dex.Missing", counts.Unknown)
	if selected == nil and souls[1] then
		selected = souls[1].Id
	end
	renderDetail()
end

local function render()
	local dex = tab == "Dex"
	view.Title.Text = Text.Get("UI.Achievements.Title")
	goldLabel.Text = DesignKit.number(tonumber(localPlayer:GetAttribute("Gold")) or 0)
	DesignKit.setTab(achievementsTab, not dex)
	DesignKit.setTab(dexTab, dex)
	achievementsList.Visible = not dex
	countFrame.Visible = not dex
	dexFrame.Visible = dex
	local current = state
	if current == nil then
		return
	end
	-- Hazır ödül var mı (sekmeden bağımsız: menü düğmesinde ünlem).
	local ready = false
	for _, achievement in Config.Achievements.Achievements do
		if
			(current.Values[achievement.Kind] or 0) >= achievement.Target
			and table.find(current.Claimed, achievement.Id) == nil
		then
			ready = true
		end
	end
	if dex then
		renderDex(current)
	else
		renderAchievements(current)
	end
	openButton:SetAttribute("Ready", ready)
	UiBuild.setText(openButton, if ready then "UI.Achievements.OpenReady" else "UI.Achievements.Open")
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
		view.Root.Visible = false
	end
end

local function bind()
	gui = UiBuild.screen("AchievementsGui", {}, function(screen)
		openButton = LobbyMenu.button(screen, "Achievements")
		build(screen)
	end)
	UiBuild.setText(openButton, "UI.Achievements.Open")
	UiBuild.setText(achievementsTabLabel, "UI.Achievements.Tab")
	UiBuild.setText(dexTabLabel, "UI.Dex.Tab")
	FullScreen.Bind(gui, view.Root)
	openButton.Activated:Connect(function()
		view.Root.Visible = true
	end)
	view.Close.Activated:Connect(function()
		view.Root.Visible = false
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
	if tab == "Achievements" then
		for _, row in rows do
			local claimText = if row.Claim.Visible then ` [{row.Claim.Text}]` else ""
			table.insert(lines, `{row.Name.Text}: {row.Hint.Text} {row.Bar.Label.Text}{claimText}`)
		end
	else
		for _, soul in souls do
			local cell = cells[soul.Id]
			table.insert(lines, `{soul.Id}: {cell.State.Text}`)
		end
	end
	return {
		Open = openButton.Text,
		Count = if tab == "Dex" then `{dexCounts[1].Text} · {dexCounts[2].Text}` else countLabel.Text,
		Rows = lines,
	}
end

function AchievementController:Init()
	bind()
	render()
	Remotes.AchievementState.OnClientEvent:Connect(onState)
	Text.OnChanged(render)
	localPlayer:GetAttributeChangedSignal("Gold"):Connect(render)
	ReplicatedStorage:GetAttributeChangedSignal("ServerRole"):Connect(updateRole)
	updateRole()
end

function AchievementController:Start() end

return AchievementController
