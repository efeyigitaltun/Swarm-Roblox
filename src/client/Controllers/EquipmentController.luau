--!strict
-- Envanter ekranı (lobide). Düzen: solda yuva filtreleri ve item kartları (ızgara), ortada 6 ekipman
-- yuvası ve kuşanılanların toplam bonusu, sağda seçili item'ın ayrıntısı (kuşan/çıkar, yükselt, sat).
-- Üstte açılmamış sandıklar, "1 aç", "hepsini aç" ve otomatik altına çevirme. Durum sunucudan
-- EquipmentState ile gelir; istemci sadece istek gönderir. Statlar ve fiyatlar sunucuyla aynı saf
-- modülden (Progression/Equipment) hesaplanır.
-- Sözleşme (docs/UI-sozlesmesi.md):
--   EquipmentGui > OpenButton, EquipmentFrame > TitleLabel, ChestsLabel, OpenOneButton, OpenAllButton,
--   AutoSellButton, ResultLabel, ListFrame, SlotsFrame, TotalLabel, CloseButton,
--   DetailFrame > NameLabel, LevelLabel, StatsLabel, EmptyLabel, EquipButton, UpgradeButton, SellButton
--   İsteğe bağlı: SlotsFrame > Slot_<yuva> (NameLabel, IconImage), FilterFrame > Filter_All, Filter_<yuva>
--   İsteğe bağlı: ListFrame/EntryTemplate (NameLabel; isteğe bağlı LevelLabel, EquippedLabel, IconImage)
--   İsteğe bağlı: ChestIconsFrame > her sandık tipi için chest_<tip> (IconImage, CountLabel)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Chests = require(ReplicatedStorage.Shared.Progression.Chests)
local Config = require(ReplicatedStorage.Shared.Config)
local Equipment = require(ReplicatedStorage.Shared.Progression.Equipment)
local Gacha = require(ReplicatedStorage.Shared.Progression.Gacha)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local StatText = require(ReplicatedStorage.Shared.Stats.StatText)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local Types = require(ReplicatedStorage.Shared.Types)
local LobbyZones = require(script.Parent.Parent.Util.LobbyZones)
local Sfx = require(script.Parent.Parent.Util.Sfx)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)

local make, label, button = UiBuild.make, UiBuild.label, UiBuild.button

local MAX_ROWS = 100 -- listede en fazla bu kadar item gösterilir (kuşanılanlar ve en iyiler önce)
-- Otomatik satış seçenekleri, sırayla dönülür: kapalı, sonra "<nadirlik> altı".
local AUTO_SELL_CYCLE: { string } = { "None", "Rare", "Epic", "Legendary" }

-- Görsel sabitler (yer tutucu; Kişi 3'ün şablonu kendi renklerini kullanır).
local RARITY_COLORS: { [string]: Color3 } = {
	Common = Color3.fromRGB(150, 150, 160),
	Uncommon = Color3.fromRGB(70, 170, 80),
	Rare = Color3.fromRGB(60, 130, 230),
	Epic = Color3.fromRGB(150, 70, 220),
	Legendary = Color3.fromRGB(230, 150, 30),
	Mythic = Color3.fromRGB(220, 50, 70),
}
local EMPTY_SLOT = Color3.fromRGB(45, 45, 60)
local SELECTED_STROKE = Color3.fromRGB(255, 255, 255)

local SPEC: UiBuild.Spec = {
	OpenButton = "GuiButton",
	EquipmentFrame = "GuiObject",
	["EquipmentFrame/TitleLabel"] = "TextLabel",
	["EquipmentFrame/ChestsLabel"] = "TextLabel",
	["EquipmentFrame/OpenOneButton"] = "GuiButton",
	["EquipmentFrame/OpenAllButton"] = "GuiButton",
	["EquipmentFrame/AutoSellButton"] = "GuiButton",
	["EquipmentFrame/ResultLabel"] = "TextLabel",
	["EquipmentFrame/ListFrame"] = "GuiObject",
	["EquipmentFrame/SlotsFrame"] = "GuiObject",
	["EquipmentFrame/TotalLabel"] = "TextLabel",
	["EquipmentFrame/DetailFrame"] = "GuiObject",
	["EquipmentFrame/DetailFrame/NameLabel"] = "TextLabel",
	["EquipmentFrame/DetailFrame/LevelLabel"] = "TextLabel",
	["EquipmentFrame/DetailFrame/StatsLabel"] = "TextLabel",
	["EquipmentFrame/DetailFrame/EmptyLabel"] = "TextLabel",
	["EquipmentFrame/DetailFrame/EquipButton"] = "GuiButton",
	["EquipmentFrame/DetailFrame/UpgradeButton"] = "GuiButton",
	["EquipmentFrame/DetailFrame/SellButton"] = "GuiButton",
	["EquipmentFrame/CloseButton"] = "GuiButton",
}
local ENTRY_SPEC: UiBuild.Spec = {
	NameLabel = "TextLabel",
}

type State = {
	Items: { Types.Item },
	Equipped: { [string]: number },
	Chests: { [string]: number },
	AutoSell: string?,
}

local EquipmentController = {}

local gui: ScreenGui
local frame: GuiObject
local list: GuiObject
local chestsLabel: TextLabel
local resultLabel: TextLabel
local totalLabel: TextLabel
local autoSellButton: TextButton
local detail: {
	Frame: GuiObject,
	Name: TextLabel,
	Level: TextLabel,
	Stats: TextLabel,
	Empty: TextLabel,
	Equip: TextButton,
	Upgrade: TextButton,
	Sell: TextButton,
}
local entryTemplate: GuiObject? = nil
local entries: { GuiObject } = {}
local loaded = false -- ilk durum geldi mi (o ana kadar ses yok)
local state: State = { Items = {}, Equipped = {}, Chests = {}, AutoSell = nil }
local selectedSeed: number? = nil -- sağ panelde gösterilen item
local filterSlot: string? = nil -- nil = tümü

local function stroke(parent: Instance)
	make("UIStroke", {
		Name = "SelectedStroke",
		Thickness = 3,
		Color = SELECTED_STROKE,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Enabled = false,
	}, parent)
end

local function setSelected(target: Instance, on: boolean)
	local found = target:FindFirstChild("SelectedStroke")
	if found and found:IsA("UIStroke") then
		found.Enabled = on
	end
end

-- Kart / yuva yer tutucusu: üstte ikon, altta seviye ve ad.
local function placeholderCard(name: string, parent: Instance?): TextButton
	local card = make("TextButton", {
		Name = name,
		Text = "",
		AutoButtonColor = true,
		BackgroundColor3 = EMPTY_SLOT,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
	}, parent) :: TextButton
	make("UICorner", { CornerRadius = UDim.new(0, 6) }, card)
	stroke(card)
	make("ImageLabel", {
		Name = "IconImage",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 4),
		Size = UDim2.new(1, -16, 0.55, 0),
		BackgroundTransparency = 1,
		ScaleType = Enum.ScaleType.Fit,
		Visible = false,
	}, card)
	label("EquippedLabel", card, {
		Position = UDim2.fromOffset(4, 2),
		Size = UDim2.fromOffset(18, 18),
		Text = "E",
		TextColor3 = Color3.fromRGB(120, 255, 140),
		TextStrokeTransparency = 0,
		Visible = false,
	})
	label("LevelLabel", card, {
		Position = UDim2.new(0, 4, 0.58, 0),
		Size = UDim2.new(1, -8, 0.17, 0),
		TextColor3 = Color3.fromRGB(255, 225, 120),
		TextStrokeTransparency = 0.3,
	})
	label("NameLabel", card, {
		Position = UDim2.new(0, 4, 0.76, 0),
		Size = UDim2.new(1, -8, 0.22, 0),
		TextStrokeTransparency = 0.3,
		TextWrapped = true,
	})
	return card
end

local function placeholder(screen: ScreenGui)
	local menuButton = button("OpenButton", screen, "", {})
	UiBuild.menuSlot(menuButton, 3)
	local panel = make("Frame", {
		Name = "EquipmentFrame",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(1040, 620),
		BackgroundColor3 = UiBuild.PANEL,
		BackgroundTransparency = 0.1,
		Visible = false,
	}, screen) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 10) }, panel)
	UiBuild.fitPanel(panel)
	local small = { TextScaled = false, TextSize = 14, Font = Enum.Font.Gotham }

	-- Üst satır: başlık, sandık ikonları, sandık düğmeleri.
	label("TitleLabel", panel, {
		Position = UDim2.fromOffset(16, 8),
		Size = UDim2.fromOffset(200, 34),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	local chestIcons = make("Frame", {
		Name = "ChestIconsFrame",
		Position = UDim2.fromOffset(224, 7),
		Size = UDim2.fromOffset(240, 36),
		BackgroundTransparency = 1,
	}, panel) :: Frame
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 4),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, chestIcons)
	for i, id in Chests.Order() do
		local slot = make("Frame", {
			Name = id,
			LayoutOrder = i,
			Size = UDim2.fromOffset(36, 36),
			BackgroundTransparency = 1,
			Visible = false,
		}, chestIcons) :: Frame
		make("ImageLabel", {
			Name = "IconImage",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ScaleType = Enum.ScaleType.Fit,
		}, slot)
		label("CountLabel", slot, {
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.fromScale(1, 1),
			Size = UDim2.fromScale(1, 0.42),
			TextXAlignment = Enum.TextXAlignment.Right,
			TextStrokeTransparency = 0,
			ZIndex = 2,
		})
	end
	button("OpenOneButton", panel, "", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -374, 0, 10),
		Size = UDim2.fromOffset(140, 30),
	})
	button("OpenAllButton", panel, "", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -226, 0, 10),
		Size = UDim2.fromOffset(120, 30),
		BackgroundColor3 = UiBuild.ACCENT,
	})
	button("AutoSellButton", panel, "", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 10),
		Size = UDim2.fromOffset(206, 30),
	})
	-- Altta ortada çıkış.
	button("CloseButton", panel, "", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -10),
		Size = UDim2.fromOffset(180, 40),
		BackgroundColor3 = Color3.fromRGB(190, 70, 70),
	})
	-- İkinci satır: sandık sayıları ve son açılışın sonucu.
	local chests = label("ChestsLabel", panel, {
		Position = UDim2.fromOffset(16, 46),
		Size = UDim2.new(0.4, -16, 0, 22),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	local result = label("ResultLabel", panel, {
		Position = UDim2.new(0.4, 0, 0, 46),
		Size = UDim2.new(0.6, -16, 0, 22),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	for key, value in small do
		(chests :: any)[key] = value
	end
	for key, value in small do
		(result :: any)[key] = value
	end

	-- Sol: yuva filtreleri + item kartları.
	local filters = make("Frame", {
		Name = "FilterFrame",
		Position = UDim2.fromOffset(12, 76),
		Size = UDim2.fromOffset(360, 30),
		BackgroundTransparency = 1,
	}, panel) :: Frame
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 4),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, filters)
	local allButton = button("Filter_All", filters, "", { Size = UDim2.fromOffset(66, 30), LayoutOrder = 0 })
	stroke(allButton)
	for i, slot in Config.Equipment.Slots do
		local filter = button(`Filter_{slot}`, filters, "", { Size = UDim2.fromOffset(45, 30), LayoutOrder = i })
		filter.TextScaled = false
		filter.TextSize = 11
		stroke(filter)
	end
	local scroll = make("ScrollingFrame", {
		Name = "ListFrame",
		Position = UDim2.fromOffset(12, 112),
		Size = UDim2.new(0, 366, 1, -172),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
	}, panel)
	make("UIGridLayout", {
		CellSize = UDim2.fromOffset(84, 104),
		CellPadding = UDim2.fromOffset(6, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, scroll)
	make("UIPadding", { PaddingTop = UDim.new(0, 3), PaddingLeft = UDim.new(0, 3) }, scroll)

	-- Orta: 6 yuva (ilk üçü solda, kalanı sağda) ve aralarında toplam bonus.
	local slots = make("Frame", {
		Name = "SlotsFrame",
		Position = UDim2.fromOffset(390, 76),
		Size = UDim2.new(0, 360, 1, -136),
		BackgroundTransparency = 1,
	}, panel) :: Frame
	local half = math.ceil(#Config.Equipment.Slots / 2)
	for i, slot in Config.Equipment.Slots do
		local column = if i <= half then 0 else 1
		local row = if i <= half then i - 1 else i - half - 1
		local card = placeholderCard(`Slot_{slot}`, slots)
		card.Position = UDim2.new(column, if column == 0 then 0 else -104, 0, row * 164)
		card.Size = UDim2.fromOffset(104, 150)
	end
	label("TotalTitleLabel", slots, {
		Position = UDim2.fromOffset(112, 0),
		Size = UDim2.new(1, -224, 0, 24),
	})
	local total = label("TotalLabel", slots, {
		Position = UDim2.fromOffset(112, 30),
		Size = UDim2.new(1, -224, 1, -30),
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
	})
	for key, value in small do
		(total :: any)[key] = value
	end

	-- Sağ: seçili item'ın ayrıntısı.
	local panelDetail = make("Frame", {
		Name = "DetailFrame",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 76),
		Size = UDim2.new(0, 270, 1, -136),
		BackgroundColor3 = UiBuild.BUTTON,
		BackgroundTransparency = 0.6,
	}, panel) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 8) }, panelDetail)
	make("ImageLabel", {
		Name = "IconImage",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 8),
		Size = UDim2.fromOffset(90, 90),
		BackgroundTransparency = 1,
		ScaleType = Enum.ScaleType.Fit,
		Visible = false,
	}, panelDetail)
	label("NameLabel", panelDetail, {
		Position = UDim2.fromOffset(10, 100),
		Size = UDim2.new(1, -20, 0, 34),
		TextStrokeTransparency = 0.4,
	})
	label("LevelLabel", panelDetail, {
		Position = UDim2.fromOffset(10, 136),
		Size = UDim2.new(1, -20, 0, 22),
		TextColor3 = Color3.fromRGB(255, 225, 120),
		TextStrokeTransparency = 0.4,
	})
	-- Statlar iki sütun: solda adlar (StatsLabel), sağda değerler (ValuesLabel).
	for _, name in { "StatsLabel", "ValuesLabel" } do
		label(name, panelDetail, {
			Position = UDim2.fromOffset(14, 168),
			Size = UDim2.new(1, -28, 1, -320),
			TextScaled = false,
			TextSize = 18,
			LineHeight = 1.15,
			TextXAlignment = if name == "StatsLabel" then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right,
			TextYAlignment = Enum.TextYAlignment.Top,
			TextStrokeTransparency = 0.5,
		})
	end
	label("EmptyLabel", panelDetail, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.new(1, -20, 0, 34),
	})
	-- Düğmeler alt alta: yükselt, kuşan/çıkar, sat.
	for i, name in { "UpgradeButton", "EquipButton", "SellButton" } do
		button(name, panelDetail, "", {
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -10 - (3 - i) * 46),
			Size = UDim2.new(1, -20, 0, 40),
			BackgroundColor3 = if name == "UpgradeButton"
				then Color3.fromRGB(110, 130, 60)
				elseif name == "SellButton" then Color3.fromRGB(130, 60, 60)
				else UiBuild.ACCENT,
		})
	end
end

local function setText(target: Instance?, text: string)
	if target and (target:IsA("TextLabel") or target:IsA("TextButton")) then
		(target :: TextLabel).Text = text
	end
end

local function itemName(item: Types.Item): string
	local config = Config.Items[item.Id]
	return if config then Text.Get(config.DisplayNameKey) else item.Id
end

local function fullName(item: Types.Item): string
	return Text.Format("UI.Equipment.ItemName", itemName(item), item.Level, Text.Get("Rarity." .. item.Rarity))
end

-- Statlar alt alta: "Hasar +%5" satırları, ayrıca ad ve değer sütunları (sağ panel için).
local function statColumns(bonuses: Types.StatBonuses): (string, string, string)
	local stats = {}
	for stat in bonuses do
		table.insert(stats, stat)
	end
	table.sort(stats)
	local lines, names, values = {}, {}, {}
	for _, stat in stats do
		local name = Text.Get("Stat." .. stat)
		local line = StatText.Format({ [stat] = bonuses[stat] } :: any)
		table.insert(lines, line)
		table.insert(names, name)
		table.insert(values, string.sub(line, #name + 2))
	end
	return table.concat(lines, "\n"), table.concat(names, "\n"), table.concat(values, "\n")
end

local function statLines(bonuses: Types.StatBonuses): string
	return (statColumns(bonuses))
end

-- Kartı (liste ya da yuva) bir item'la doldurur; item nil ise boş yuva.
local function fillCard(card: Instance, item: Types.Item?, emptyText: string, equipped: boolean)
	if card:IsA("GuiObject") and card:GetAttribute("KeepColor") ~= true then
		card.BackgroundColor3 = if item then RARITY_COLORS[item.Rarity] or EMPTY_SLOT else EMPTY_SLOT
	end
	local config = item and Config.Items[item.Id]
	UiBuild.setIcon(card, config and config.IconAssetId)
	setText(card:FindFirstChild("NameLabel", true), if item then itemName(item) else emptyText)
	setText(card:FindFirstChild("LevelLabel", true), if item then Text.Format("UI.Equipment.Level", item.Level) else "")
	local mark = card:FindFirstChild("EquippedLabel", true)
	if mark and mark:IsA("GuiObject") then
		mark.Visible = equipped
	end
	card:SetAttribute("Seed", if item then item.Seed else nil)
	card:SetAttribute("Rarity", if item then item.Rarity else nil)
end

-- Karta tıklanınca çağrılır (kart düğme değilse üstüne görünmez bir düğme konur).
local function onClick(card: GuiObject, callback: () -> ())
	local target: GuiButton
	if card:IsA("GuiButton") then
		target = card
	else
		target = make("TextButton", {
			Name = "SelectButton",
			Text = "",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			ZIndex = card.ZIndex + 5,
		}, card) :: TextButton
	end
	target.Activated:Connect(callback)
end

local render: () -> ()

local function selectItem(seed: number?)
	selectedSeed = seed
	render()
end

local function newEntry(): GuiObject
	local template = entryTemplate
	local entry = if template then template:Clone() else placeholderCard("ItemEntry", nil)
	entry.Name = "ItemEntry"
	entry.Visible = true
	onClick(entry, function()
		local seed = entry:GetAttribute("Seed")
		if type(seed) == "number" then
			selectItem(seed)
		end
	end)
	entry.Parent = list
	return entry
end

local function equippedSet(): { [number]: boolean }
	local set = {}
	for _, seed in state.Equipped do
		set[seed] = true
	end
	return set
end

-- Sıra: kuşanılanlar, sonra nadirlik ve seviye (yüksekten), sonra item tipi.
local function sortedItems(equipped: { [number]: boolean }): { Types.Item }
	local items = {}
	for _, item in state.Items do
		local config = Config.Items[item.Id]
		if filterSlot == nil or (config and config.Slot == filterSlot) then
			table.insert(items, item)
		end
	end
	table.sort(items, function(a, b)
		local ea, eb = equipped[a.Seed] == true, equipped[b.Seed] == true
		if ea ~= eb then
			return ea
		end
		local ra, rb = Gacha.Rank(a.Rarity), Gacha.Rank(b.Rarity)
		if ra ~= rb then
			return ra > rb
		end
		if a.Level ~= b.Level then
			return a.Level > b.Level
		end
		if a.Id ~= b.Id then
			return a.Id < b.Id
		end
		return a.Seed < b.Seed
	end)
	return items
end

local function renderChestIcon(id: string, count: number)
	local slot = UiBuild.find(frame, `ChestIconsFrame/{id}`)
	if not (slot and slot:IsA("GuiObject")) then
		return
	end
	UiBuild.setIcon(slot, Config.Chests.Types[id].IconAssetId)
	local icon = slot:FindFirstChild("IconImage", true)
	slot.Visible = count > 0 and icon ~= nil and icon:IsA("ImageLabel") and icon.Visible
	setText(slot:FindFirstChild("CountLabel", true), `x{count}`)
end

local function renderDetail(item: Types.Item?, equipped: { [number]: boolean })
	local has = item ~= nil
	detail.Empty.Visible = not has
	for _, part in
		{ detail.Name, detail.Level, detail.Stats, detail.Equip, detail.Upgrade, detail.Sell } :: { GuiObject }
	do
		part.Visible = has
	end
	local valuesLabel = detail.Frame:FindFirstChild("ValuesLabel", true)
	if valuesLabel and valuesLabel:IsA("GuiObject") then
		valuesLabel.Visible = has
	end
	if detail.Frame:GetAttribute("KeepColor") ~= true then
		detail.Frame.BackgroundColor3 = if item then RARITY_COLORS[item.Rarity] or UiBuild.BUTTON else UiBuild.BUTTON
	end
	if item == nil then
		UiBuild.setIcon(detail.Frame, nil)
		return
	end
	local config = Config.Items[item.Id]
	UiBuild.setIcon(detail.Frame, config and config.IconAssetId)
	detail.Name.Text = itemName(item)
	local slotName = if config then Text.Get("Slot." .. config.Slot) else ""
	detail.Level.Text =
		Text.Format("UI.Equipment.DetailLevel", item.Level, Text.Get("Rarity." .. item.Rarity), slotName)
	local lines, names, values = statColumns(Equipment.Stats(item))
	if valuesLabel and valuesLabel:IsA("TextLabel") then
		detail.Stats.Text = names
		valuesLabel.Text = values
	else
		detail.Stats.Text = lines
	end
	local isEquipped = equipped[item.Seed] == true
	detail.Equip.Text = Text.Get(if isEquipped then "UI.Equipment.Unequip" else "UI.Equipment.Equip")
	local cost = Equipment.UpgradeCost(item)
	detail.Upgrade.Text = if cost then Text.Format("UI.Equipment.Upgrade", cost) else Text.Get("UI.Equipment.MaxLevel")
	detail.Sell.Visible = not isEquipped
	detail.Sell.Text = Text.Format("UI.Equipment.Sell", Equipment.SellValue(item))
end

function render()
	local chestParts = {}
	for _, id in Chests.Order() do
		local count = state.Chests[id]
		renderChestIcon(id, count or 0)
		if count and count > 0 then
			table.insert(chestParts, `{count} {Text.Get("Rarity." .. Config.Chests.Types[id].Rarity)}`)
		end
	end
	chestsLabel.Text = if #chestParts > 0
		then Text.Format("UI.Equipment.Chests", table.concat(chestParts, ", "))
		else Text.Get("UI.Equipment.NoChests")
	autoSellButton.Text = if state.AutoSell
		then Text.Format("UI.Equipment.AutoSell", Text.Get("Rarity." .. state.AutoSell))
		else Text.Get("UI.Equipment.AutoSellOff")

	local bySeed: { [number]: Types.Item } = {}
	for _, item in state.Items do
		bySeed[item.Seed] = item
	end
	if selectedSeed and bySeed[selectedSeed] == nil then
		selectedSeed = nil -- satıldı
	end

	-- Yuvalar ve toplam bonus.
	local equippedItems = {}
	for _, slot in Config.Equipment.Slots do
		local seed = state.Equipped[slot]
		local item = seed and bySeed[seed]
		if item then
			table.insert(equippedItems, item)
		end
		local card = UiBuild.find(frame, `SlotsFrame/Slot_{slot}`)
		if card then
			fillCard(card, item or nil, Text.Get("Slot." .. slot), false)
			setSelected(card, item ~= nil and item.Seed == selectedSeed)
		end
	end
	totalLabel.Text = if #equippedItems > 0
		then statLines(Equipment.Total(equippedItems))
		else Text.Get("UI.Equipment.NoBonus")

	-- Filtre düğmeleri.
	local allFilter = UiBuild.find(frame, "FilterFrame/Filter_All")
	if allFilter then
		setSelected(allFilter, filterSlot == nil)
	end
	for _, slot in Config.Equipment.Slots do
		local filter = UiBuild.find(frame, `FilterFrame/Filter_{slot}`)
		if filter then
			setSelected(filter, filterSlot == slot)
		end
	end

	-- Kartlar.
	local equipped = equippedSet()
	local items = sortedItems(equipped)
	local shown = math.min(#items, MAX_ROWS)
	for i = 1, shown do
		local item = items[i]
		local entry = entries[i]
		if entry == nil then
			entry = newEntry()
			entries[i] = entry
		end
		entry.LayoutOrder = i
		entry.Visible = true
		fillCard(entry, item, "", equipped[item.Seed] == true)
		setSelected(entry, item.Seed == selectedSeed)
	end
	for i = shown + 1, #entries do
		entries[i].Visible = false
	end

	renderDetail(if selectedSeed then bySeed[selectedSeed] else nil, equipped)
end

local function describeOpened(opened: any): string
	local lines = {}
	local kept = {}
	for _, rarity in Gacha.ORDER do
		local count = type(opened.Kept) == "table" and tonumber(opened.Kept[rarity])
		if count and count > 0 then
			table.insert(kept, `{count} {Text.Get("Rarity." .. rarity)}`)
		end
	end
	if #kept > 0 then
		table.insert(lines, Text.Format("UI.Equipment.Opened", tonumber(opened.Opened) or 0, table.concat(kept, ", ")))
	end
	local sold = tonumber(opened.Sold) or 0
	if sold > 0 then
		table.insert(lines, Text.Format("UI.Equipment.AutoSold", sold, tonumber(opened.Gold) or 0))
	end
	return table.concat(lines, "  ·  ")
end

-- Yeni durumu eskisiyle karşılaştırıp olan işin sesini çalar (sunucu kabul ettiyse durum değişir).
local function playChange(old: State, new: State, opened: boolean)
	if opened then
		local best: string? = nil
		for _, id in Chests.Order() do -- düşük nadirlikten yükseğe
			if (new.Chests[id] or 0) < (old.Chests[id] or 0) then
				best = Config.Chests.Types[id].Rarity
			end
		end
		Sfx.Play(best and Config.Sounds.ChestSounds[best] or "ChestOpen")
		return
	end
	for slot, seed in new.Equipped do
		if old.Equipped[slot] ~= seed then
			Sfx.Play(Config.Sounds.EquipSounds[slot] or "EquipItem")
			return
		end
	end
	local levels: { [number]: number } = {}
	for _, item in old.Items do
		levels[item.Seed] = item.Level
	end
	for _, item in new.Items do
		if item.Level > (levels[item.Seed] or item.Level) then
			Sfx.Play("EquipmentUpgrade")
			return
		end
	end
end

local function onState(payload: any)
	if type(payload) ~= "table" or type(payload.Items) ~= "table" then
		return
	end
	local old = state
	state = {
		Items = payload.Items,
		Equipped = if type(payload.Equipped) == "table" then payload.Equipped else {},
		Chests = if type(payload.Chests) == "table" then payload.Chests else {},
		AutoSell = if type(payload.AutoSell) == "string" then payload.AutoSell else nil,
	}
	if loaded then
		playChange(old, state, type(payload.Opened) == "table")
	end
	loaded = true
	if type(payload.Opened) == "table" then
		resultLabel.Text = describeOpened(payload.Opened)
	end
	render()
end

local function updateRole()
	local lobby = ReplicatedStorage:GetAttribute("ServerRole") ~= "Run"
	gui.Enabled = lobby
	if not lobby then
		frame.Visible = false
	end
end

local function slotOf(seed: number): string?
	for slot, equippedSeed in state.Equipped do
		if equippedSeed == seed then
			return slot
		end
	end
	return nil
end

local function bind()
	gui = UiBuild.screen("EquipmentGui", SPEC, placeholder)
	frame = UiBuild.get(gui, "EquipmentFrame")
	list = UiBuild.get(gui, "EquipmentFrame/ListFrame")
	chestsLabel = UiBuild.get(gui, "EquipmentFrame/ChestsLabel")
	resultLabel = UiBuild.get(gui, "EquipmentFrame/ResultLabel")
	totalLabel = UiBuild.get(gui, "EquipmentFrame/TotalLabel")
	autoSellButton = UiBuild.get(gui, "EquipmentFrame/AutoSellButton")
	detail = {
		Frame = UiBuild.get(gui, "EquipmentFrame/DetailFrame"),
		Name = UiBuild.get(gui, "EquipmentFrame/DetailFrame/NameLabel"),
		Level = UiBuild.get(gui, "EquipmentFrame/DetailFrame/LevelLabel"),
		Stats = UiBuild.get(gui, "EquipmentFrame/DetailFrame/StatsLabel"),
		Empty = UiBuild.get(gui, "EquipmentFrame/DetailFrame/EmptyLabel"),
		Equip = UiBuild.get(gui, "EquipmentFrame/DetailFrame/EquipButton"),
		Upgrade = UiBuild.get(gui, "EquipmentFrame/DetailFrame/UpgradeButton"),
		Sell = UiBuild.get(gui, "EquipmentFrame/DetailFrame/SellButton"),
	}
	resultLabel.Text = ""
	local template = list:FindFirstChild("EntryTemplate")
	if template and template:IsA("GuiObject") then
		local missing = UiBuild.missing(template, ENTRY_SPEC)
		if #missing == 0 then
			template.Visible = false
			entryTemplate = template
		else
			warn(
				`[UI] EquipmentGui EntryTemplate eksik: {table.concat(missing, ", ")}. Yer tutucu kart kullanılıyor.`
			)
		end
	end
	local texts: { [string]: string } = {
		OpenButton = "UI.Equipment.Open",
		["EquipmentFrame/TitleLabel"] = "UI.Equipment.Title",
		["EquipmentFrame/OpenOneButton"] = "UI.Equipment.OpenOne",
		["EquipmentFrame/OpenAllButton"] = "UI.Equipment.OpenAll",
		["EquipmentFrame/CloseButton"] = "UI.Gacha.Close",
		["EquipmentFrame/DetailFrame/EmptyLabel"] = "UI.Equipment.NothingSelected",
	}
	if UiBuild.find(gui, "EquipmentFrame/TotalTitleLabel") then
		texts["EquipmentFrame/TotalTitleLabel"] = "UI.Equipment.TotalTitle"
	end
	if UiBuild.find(gui, "EquipmentFrame/FilterFrame/Filter_All") then
		texts["EquipmentFrame/FilterFrame/Filter_All"] = "UI.Equipment.All"
	end
	for _, slot in Config.Equipment.Slots do
		local path = `EquipmentFrame/FilterFrame/Filter_{slot}`
		if UiBuild.find(gui, path) then
			texts[path] = "Slot." .. slot
		end
	end
	UiBuild.setTexts(gui, texts)

	-- Filtreler: Tümü + her yuva.
	local allFilter = UiBuild.find(frame, "FilterFrame/Filter_All")
	if allFilter and allFilter:IsA("GuiObject") then
		onClick(allFilter, function()
			filterSlot = nil
			render()
		end)
	end
	for _, slot in Config.Equipment.Slots do
		local filter = UiBuild.find(frame, `FilterFrame/Filter_{slot}`)
		if filter and filter:IsA("GuiObject") then
			onClick(filter, function()
				filterSlot = slot
				render()
			end)
		end
		-- Yuvaya tıklayınca kuşanılan item seçilir ve liste o yuvaya süzülür.
		local card = UiBuild.find(frame, `SlotsFrame/Slot_{slot}`)
		if card and card:IsA("GuiObject") then
			onClick(card, function()
				filterSlot = slot
				local seed = state.Equipped[slot]
				selectedSeed = if type(seed) == "number" then seed else selectedSeed
				render()
			end)
		end
	end

	detail.Equip.Activated:Connect(function()
		local seed = selectedSeed
		if seed == nil then
			return
		end
		local slot = slotOf(seed)
		if slot then
			Remotes.EquipmentRequest:FireServer("Unequip", slot)
		else
			Remotes.EquipmentRequest:FireServer("Equip", seed)
		end
	end)
	detail.Upgrade.Activated:Connect(function()
		if selectedSeed then
			Remotes.EquipmentRequest:FireServer("Upgrade", selectedSeed)
		end
	end)
	detail.Sell.Activated:Connect(function()
		if selectedSeed then
			Remotes.EquipmentRequest:FireServer("Sell", selectedSeed)
		end
	end)

	local openButton = UiBuild.get(gui, "OpenButton") :: GuiButton
	local closeButton = UiBuild.get(gui, "EquipmentFrame/CloseButton") :: GuiButton
	local openOne = UiBuild.get(gui, "EquipmentFrame/OpenOneButton") :: GuiButton
	local openAll = UiBuild.get(gui, "EquipmentFrame/OpenAllButton") :: GuiButton
	openButton.Activated:Connect(function()
		frame.Visible = not frame.Visible
	end)
	-- Lobide Envanter Salonu'na ya da Sandık Açma'ya girince de açılır (Config/Lobby Zones).
	LobbyZones.watch("zone_inventory", frame)
	LobbyZones.watch("zone_chests", frame)
	closeButton.Activated:Connect(function()
		frame.Visible = false
	end)
	openOne.Activated:Connect(function()
		Remotes.EquipmentRequest:FireServer("OpenOne")
	end)
	openAll.Activated:Connect(function()
		Remotes.EquipmentRequest:FireServer("OpenAll")
	end)
	autoSellButton.Activated:Connect(function()
		local index = table.find(AUTO_SELL_CYCLE, state.AutoSell or "None") or 1
		Remotes.EquipmentRequest:FireServer("AutoSell", AUTO_SELL_CYCLE[index % #AUTO_SELL_CYCLE + 1])
	end)
end

-- Test için: ekranın görünen hali.
function EquipmentController.GetState(_self: typeof(EquipmentController)): { [string]: any }
	local bySeed: { [number]: Types.Item } = {}
	for _, item in state.Items do
		bySeed[item.Seed] = item
	end
	local slotLines = {}
	for _, slot in Config.Equipment.Slots do
		local seed = state.Equipped[slot]
		local item = seed and bySeed[seed]
		local slotName = Text.Get("Slot." .. slot)
		table.insert(
			slotLines,
			if item
				then Text.Format("UI.Equipment.SlotItem", slotName, fullName(item))
				else Text.Format("UI.Equipment.SlotEmpty", slotName)
		)
	end
	local cards = {}
	for _, entry in entries do
		if entry.Visible and #cards < 8 then
			local name = entry:FindFirstChild("NameLabel", true) :: TextLabel
			table.insert(cards, `{name.Text} ({entry:GetAttribute("Rarity")})`)
		end
	end
	return {
		Enabled = gui.Enabled,
		Chests = chestsLabel.Text,
		AutoSell = autoSellButton.Text,
		Slots = table.concat(slotLines, "   "),
		Total = totalLabel.Text,
		Filter = filterSlot or "All",
		Result = resultLabel.Text,
		ItemCount = #state.Items,
		Cards = table.concat(cards, "\n"),
		Selected = if detail.Name.Visible
			then `{detail.Name.Text} | {detail.Level.Text} | {detail.Equip.Text} | {detail.Upgrade.Text} | {if detail.Sell.Visible
				then detail.Sell.Text
				else "-"}`
			else detail.Empty.Text,
	}
end

-- Test için: item seç (seed) ve süz (yuva ya da nil).
function EquipmentController.Select(_self: typeof(EquipmentController), seed: number?, slot: string?)
	filterSlot = slot
	selectItem(seed)
end

function EquipmentController:Init()
	bind()
	render()
	Remotes.EquipmentState.OnClientEvent:Connect(onState)
	Text.OnChanged(render)
	ReplicatedStorage:GetAttributeChangedSignal("ServerRole"):Connect(updateRole)
	updateRole()
end

function EquipmentController:Start() end

return EquipmentController
