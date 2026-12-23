--!strict
-- Ruhlar ekranı (lobide): sahip olunan Soul'lar, Tier, parçalar, kuşanma ve güçlendirme.
-- Durum sunucudan SoulState ile gelir; istemci sadece istek gönderir (eylem, Soul ID).
-- Sözleşme (docs/UI-sozlesmesi.md):
--   SoulGui > OpenButton, SoulFrame > TitleLabel, SlotsLabel, ShardsLabel, ListFrame, CloseButton
--   İsteğe bağlı: SoulFrame/ListFrame/EntryTemplate (NameLabel, TierLabel, EquipButton,
--   UnslotButton, UpgradeButton, IconImage, InfoButton); yoksa yer tutucu satır çizilir.
-- Satırın üzerine gelince ya da "i"ye basınca yetenek açıklamaları açılır (Util/SoulInfo).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Gacha = require(ReplicatedStorage.Shared.Progression.Gacha)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local SoulInfo = require(script.Parent.Parent.Util.SoulInfo)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)

local make, label, button = UiBuild.make, UiBuild.label, UiBuild.button

local SPEC: UiBuild.Spec = {
	OpenButton = "GuiButton",
	SoulFrame = "GuiObject",
	["SoulFrame/TitleLabel"] = "TextLabel",
	["SoulFrame/SlotsLabel"] = "TextLabel",
	["SoulFrame/ShardsLabel"] = "TextLabel",
	["SoulFrame/ListFrame"] = "GuiObject",
	["SoulFrame/CloseButton"] = "GuiButton",
}
local ENTRY_SPEC: UiBuild.Spec = {
	NameLabel = "TextLabel",
	TierLabel = "TextLabel",
	EquipButton = "GuiButton",
	UnslotButton = "GuiButton",
	UpgradeButton = "GuiButton",
}

type State = {
	Souls: { [string]: { Tier: number } },
	Slots: { string },
	SlotCount: number,
	Equipped: string?,
	Shards: { [string]: number },
}

local SoulController = {}

local gui: ScreenGui
local frame: GuiObject
local list: GuiObject
local slotsLabel: TextLabel
local shardsLabel: TextLabel
local entryTemplate: GuiObject? = nil
local entries: { GuiObject } = {}
local state: State = { Souls = {}, Slots = {}, SlotCount = 1, Equipped = nil, Shards = {} }

local function placeholder(screen: ScreenGui)
	local menuButton = button("OpenButton", screen, "", {})
	UiBuild.menuSlot(menuButton, 2)
	local panel = make("Frame", {
		Name = "SoulFrame",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(480, 440),
		BackgroundColor3 = UiBuild.PANEL,
		BackgroundTransparency = 0.1,
		Visible = false,
	}, screen) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 10) }, panel)
	UiBuild.fitPanel(panel)
	label("TitleLabel", panel, { Position = UDim2.fromOffset(10, 8), Size = UDim2.new(1, -20, 0, 32) })
	label("SlotsLabel", panel, { Position = UDim2.fromOffset(16, 44), Size = UDim2.new(0.5, -16, 0, 22) })
	label("ShardsLabel", panel, {
		Position = UDim2.fromOffset(16, 68),
		Size = UDim2.new(1, -32, 0, 20),
		TextScaled = false,
		TextSize = 14,
		Font = Enum.Font.Gotham,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	local scroll = make("ScrollingFrame", {
		Name = "ListFrame",
		Position = UDim2.fromOffset(12, 96),
		Size = UDim2.new(1, -24, 1, -150),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
	}, panel)
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, scroll)
	button("CloseButton", panel, "", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -10),
		Size = UDim2.fromOffset(140, 34),
	})
end

local function placeholderEntry(): GuiObject
	local row = make("Frame", {
		Name = "SoulEntry",
		Size = UDim2.new(1, -8, 0, 64),
		BackgroundColor3 = UiBuild.BUTTON,
		BackgroundTransparency = 0.4,
	}) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 8) }, row)
	label("NameLabel", row, {
		Position = UDim2.fromOffset(10, 4),
		Size = UDim2.new(0.45, -34, 0, 28),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	label("TierLabel", row, {
		Position = UDim2.fromOffset(10, 34),
		Size = UDim2.new(0.45, 0, 0, 22),
		TextScaled = false,
		TextSize = 14,
		Font = Enum.Font.Gotham,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	button("EquipButton", row, "", { Position = UDim2.new(0.47, 0, 0, 6), Size = UDim2.new(0.24, 0, 0, 24) })
	button("UnslotButton", row, "", { Position = UDim2.new(0.47, 0, 0, 34), Size = UDim2.new(0.24, 0, 0, 24) })
	button("UpgradeButton", row, "", {
		Position = UDim2.new(0.73, 0, 0, 6),
		Size = UDim2.new(0.26, -6, 0, 52),
		BackgroundColor3 = UiBuild.ACCENT,
	})
	UiBuild.iconSlot(row, 52, { "NameLabel", "TierLabel" })
	return row
end

local function setText(target: Instance, text: string)
	if target:IsA("TextLabel") or target:IsA("TextButton") then
		(target :: TextLabel).Text = text
	end
end

local function newEntry(): GuiObject
	local template = entryTemplate
	local entry = if template then template:Clone() else placeholderEntry()
	entry.Visible = true
	local equip = UiBuild.get(entry, "EquipButton") :: GuiButton
	local unslot = UiBuild.get(entry, "UnslotButton") :: GuiButton
	local upgrade = UiBuild.get(entry, "UpgradeButton") :: GuiButton
	equip.Activated:Connect(function()
		local soulId = entry:GetAttribute("SoulId")
		if type(soulId) == "string" then
			Remotes.SoulRequest:FireServer("Equip", soulId)
		end
	end)
	unslot.Activated:Connect(function()
		local soulId = entry:GetAttribute("SoulId")
		if type(soulId) == "string" then
			Remotes.SoulRequest:FireServer("Unslot", soulId)
		end
	end)
	upgrade.Activated:Connect(function()
		local soulId = entry:GetAttribute("SoulId")
		if type(soulId) == "string" then
			Remotes.SoulRequest:FireServer("Upgrade", soulId)
		end
	end)
	SoulInfo.BindRow(entry, function()
		return entry:GetAttribute("SoulId") :: string?
	end, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(0.45, 6, 0, 4),
		Size = UDim2.fromOffset(28, 28),
	})
	entry.Parent = list
	return entry
end

-- Sıra: kuşanılan, slottakiler, sonra nadirlik (yüksekten) ve ad.
local function sortedSouls(): { string }
	local ids: { string } = {}
	for soulId in state.Souls do
		if Config.Souls[soulId] then
			table.insert(ids, soulId)
		end
	end
	table.sort(ids, function(a, b)
		local ea, eb = a == state.Equipped, b == state.Equipped
		if ea ~= eb then
			return ea
		end
		local sa, sb = table.find(state.Slots, a) ~= nil, table.find(state.Slots, b) ~= nil
		if sa ~= sb then
			return sa
		end
		local ra, rb = Gacha.Rank(Config.Souls[a].Rarity), Gacha.Rank(Config.Souls[b].Rarity)
		if ra ~= rb then
			return ra > rb
		end
		return a < b
	end)
	return ids
end

local function render()
	slotsLabel.Text = Text.Format("UI.Soul.Slots", #state.Slots, state.SlotCount)
	local shardParts = {}
	for _, rarity in Gacha.ORDER do
		local count = state.Shards[rarity]
		if count and count > 0 then
			table.insert(shardParts, `{Text.Get("Rarity." .. rarity)} {count}`)
		end
	end
	shardsLabel.Text = Text.Format("UI.Soul.Shards", if #shardParts > 0 then table.concat(shardParts, " · ") else "0")

	local ids = sortedSouls()
	for i, soulId in ids do
		local entry = entries[i]
		if entry == nil then
			entry = newEntry()
			entries[i] = entry
		end
		local config = Config.Souls[soulId]
		local tier = state.Souls[soulId].Tier
		local equipped = soulId == state.Equipped
		local slotted = table.find(state.Slots, soulId) ~= nil
		entry:SetAttribute("SoulId", soulId)
		entry.LayoutOrder = i
		entry.Visible = true
		UiBuild.setIcon(entry, config.IconAssetId)
		local name = Text.Get(config.DisplayNameKey)
		setText(
			UiBuild.get(entry, "NameLabel"),
			if slotted and not equipped then `{name} ({Text.Get("UI.Soul.InSlot")})` else name
		)
		setText(
			UiBuild.get(entry, "TierLabel"),
			Text.Format("UI.Soul.Tier", Text.Get("Rarity." .. config.Rarity), tier, #config.Tiers)
		)
		setText(UiBuild.get(entry, "EquipButton"), Text.Get(if equipped then "UI.Soul.Equipped" else "UI.Soul.Equip"))
		local unslot = UiBuild.get(entry, "UnslotButton") :: GuiObject
		unslot.Visible = slotted
		setText(unslot, Text.Get("UI.Soul.Unslot"))
		local upgrade = UiBuild.get(entry, "UpgradeButton")
		if tier >= #config.Tiers then
			setText(upgrade, Text.Get("UI.Soul.MaxTier"))
		else
			setText(upgrade, Text.Format("UI.Soul.Upgrade", config.ShardCostPerTier[tier + 1]))
		end
	end
	for i = #ids + 1, #entries do
		entries[i].Visible = false
	end
end

local function onState(payload: any)
	if type(payload) ~= "table" or type(payload.Souls) ~= "table" then
		return
	end
	state = {
		Souls = payload.Souls,
		Slots = if type(payload.Slots) == "table" then payload.Slots else {},
		SlotCount = tonumber(payload.SlotCount) or 1,
		Equipped = if type(payload.Equipped) == "string" then payload.Equipped else nil,
		Shards = if type(payload.Shards) == "table" then payload.Shards else {},
	}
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
	gui = UiBuild.screen("SoulGui", SPEC, placeholder)
	frame = UiBuild.get(gui, "SoulFrame")
	list = UiBuild.get(gui, "SoulFrame/ListFrame")
	slotsLabel = UiBuild.get(gui, "SoulFrame/SlotsLabel")
	shardsLabel = UiBuild.get(gui, "SoulFrame/ShardsLabel")
	local template = list:FindFirstChild("EntryTemplate")
	if template and template:IsA("GuiObject") then
		local missing = UiBuild.missing(template, ENTRY_SPEC)
		if #missing == 0 then
			template.Visible = false
			entryTemplate = template
		else
			warn(`[UI] SoulGui EntryTemplate eksik: {table.concat(missing, ", ")}. Yer tutucu satır kullanılıyor.`)
		end
	end
	UiBuild.setTexts(gui, {
		OpenButton = "UI.Soul.Open",
		["SoulFrame/TitleLabel"] = "UI.Soul.Title",
		["SoulFrame/CloseButton"] = "UI.Gacha.Close",
	})
	local openButton = UiBuild.get(gui, "OpenButton") :: GuiButton
	local closeButton = UiBuild.get(gui, "SoulFrame/CloseButton") :: GuiButton
	openButton.Activated:Connect(function()
		frame.Visible = not frame.Visible
	end)
	closeButton.Activated:Connect(function()
		frame.Visible = false
	end)
end

-- Test için: ekranın görünen hali.
function SoulController.GetState(_self: typeof(SoulController)): { [string]: any }
	local rows = {}
	for _, entry in entries do
		if entry.Visible then
			local nameLabel = UiBuild.get(entry, "NameLabel") :: TextLabel
			local tierLabel = UiBuild.get(entry, "TierLabel") :: TextLabel
			local equip = UiBuild.get(entry, "EquipButton") :: TextButton
			local upgrade = UiBuild.get(entry, "UpgradeButton") :: TextButton
			table.insert(rows, `{nameLabel.Text} | {tierLabel.Text} | {equip.Text} | {upgrade.Text}`)
		end
	end
	return {
		Enabled = gui.Enabled,
		Slots = slotsLabel.Text,
		Shards = shardsLabel.Text,
		Rows = table.concat(rows, "\n"),
	}
end

function SoulController:Init()
	bind()
	render()
	Remotes.SoulState.OnClientEvent:Connect(onState)
	Text.OnChanged(render)
	ReplicatedStorage:GetAttributeChangedSignal("ServerRole"):Connect(updateRole)
	updateRole()
end

function SoulController:Start() end

return SoulController
