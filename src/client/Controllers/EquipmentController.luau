--!strict
-- Envanter ekranı (lobide): açılmamış sandıklar, "hepsini aç", otomatik altına çevirme, 6 ekipman yuvası
-- ve item listesi (kuşan, yükselt, sat). Durum sunucudan EquipmentState ile gelir; istemci sadece
-- istek gönderir. Statlar ve fiyatlar sunucuyla aynı saf modülden (Progression/Equipment) hesaplanır.
-- Sözleşme (docs/UI-sozlesmesi.md):
--   EquipmentGui > OpenButton, EquipmentFrame > TitleLabel, ChestsLabel, OpenOneButton, OpenAllButton,
--   AutoSellButton, SlotsLabel, ResultLabel, ListFrame, CloseButton
--   İsteğe bağlı: EquipmentFrame/ListFrame/EntryTemplate (NameLabel, StatsLabel, EquipButton,
--   UpgradeButton, SellButton, IconImage); yoksa yer tutucu satır çizilir.
--   İsteğe bağlı: EquipmentFrame/ChestIconsFrame > her sandık tipi için chest_<tip> (IconImage, CountLabel)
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

local SPEC: UiBuild.Spec = {
	OpenButton = "GuiButton",
	EquipmentFrame = "GuiObject",
	["EquipmentFrame/TitleLabel"] = "TextLabel",
	["EquipmentFrame/ChestsLabel"] = "TextLabel",
	["EquipmentFrame/OpenOneButton"] = "GuiButton",
	["EquipmentFrame/OpenAllButton"] = "GuiButton",
	["EquipmentFrame/AutoSellButton"] = "GuiButton",
	["EquipmentFrame/SlotsLabel"] = "TextLabel",
	["EquipmentFrame/ResultLabel"] = "TextLabel",
	["EquipmentFrame/ListFrame"] = "GuiObject",
	["EquipmentFrame/CloseButton"] = "GuiButton",
}
local ENTRY_SPEC: UiBuild.Spec = {
	NameLabel = "TextLabel",
	StatsLabel = "TextLabel",
	EquipButton = "GuiButton",
	UpgradeButton = "GuiButton",
	SellButton = "GuiButton",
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
local slotsLabel: TextLabel
local resultLabel: TextLabel
local autoSellButton: TextButton
local entryTemplate: GuiObject? = nil
local entries: { GuiObject } = {}
local loaded = false -- ilk durum geldi mi (o ana kadar ses yok)
local state: State = { Items = {}, Equipped = {}, Chests = {}, AutoSell = nil }

local function placeholder(screen: ScreenGui)
	local menuButton = button("OpenButton", screen, "", {})
	UiBuild.menuSlot(menuButton, 3)
	local panel = make("Frame", {
		Name = "EquipmentFrame",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(600, 540),
		BackgroundColor3 = UiBuild.PANEL,
		BackgroundTransparency = 0.1,
		Visible = false,
	}, screen) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 10) }, panel)
	UiBuild.fitPanel(panel)
	local small = { TextScaled = false, TextSize = 14, Font = Enum.Font.Gotham }
	label("TitleLabel", panel, { Position = UDim2.fromOffset(10, 8), Size = UDim2.new(1, -20, 0, 30) })
	label("ChestsLabel", panel, {
		Position = UDim2.fromOffset(16, 42),
		Size = UDim2.new(1, -32, 0, 20),
		TextScaled = false,
		TextSize = 15,
		Font = Enum.Font.GothamMedium,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	button("OpenOneButton", panel, "", { Position = UDim2.fromOffset(16, 66), Size = UDim2.fromOffset(150, 30) })
	button("OpenAllButton", panel, "", {
		Position = UDim2.fromOffset(174, 66),
		Size = UDim2.fromOffset(150, 30),
		BackgroundColor3 = UiBuild.ACCENT,
	})
	button("AutoSellButton", panel, "", { Position = UDim2.fromOffset(332, 66), Size = UDim2.new(1, -348, 0, 30) })
	-- Sahip olunan sandıkların ikonları, başlığın sağında (ikonu yüklenmemiş tip gizli).
	local chestIcons = make("Frame", {
		Name = "ChestIconsFrame",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 5),
		Size = UDim2.fromOffset(200, 36),
		BackgroundTransparency = 1,
	}, panel) :: Frame
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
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
	local result = label("ResultLabel", panel, {
		Position = UDim2.fromOffset(16, 100),
		Size = UDim2.new(1, -32, 0, 34),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = true,
	})
	for key, value in small do
		(result :: any)[key] = value
	end
	local slots = label("SlotsLabel", panel, {
		Position = UDim2.fromOffset(16, 136),
		Size = UDim2.new(1, -32, 0, 54),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
	})
	for key, value in small do
		(slots :: any)[key] = value
	end
	local scroll = make("ScrollingFrame", {
		Name = "ListFrame",
		Position = UDim2.fromOffset(12, 196),
		Size = UDim2.new(1, -24, 1, -250),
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
		Name = "ItemEntry",
		Size = UDim2.new(1, -8, 0, 58),
		BackgroundColor3 = UiBuild.BUTTON,
		BackgroundTransparency = 0.4,
	}) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 8) }, row)
	label("NameLabel", row, {
		Position = UDim2.fromOffset(10, 4),
		Size = UDim2.new(0.55, 0, 0, 24),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	label("StatsLabel", row, {
		Position = UDim2.fromOffset(10, 30),
		Size = UDim2.new(0.55, 0, 0, 22),
		TextScaled = false,
		TextSize = 13,
		Font = Enum.Font.Gotham,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	button("EquipButton", row, "", { Position = UDim2.new(0.57, 0, 0, 6), Size = UDim2.new(0.2, -4, 0, 46) })
	button("UpgradeButton", row, "", {
		Position = UDim2.new(0.77, 0, 0, 6),
		Size = UDim2.new(0.23, -6, 0, 22),
		BackgroundColor3 = UiBuild.ACCENT,
	})
	button("SellButton", row, "", { Position = UDim2.new(0.77, 0, 0, 30), Size = UDim2.new(0.23, -6, 0, 22) })
	UiBuild.iconSlot(row, 46, { "NameLabel", "StatsLabel" })
	return row
end

local function setText(target: Instance, text: string)
	if target:IsA("TextLabel") or target:IsA("TextButton") then
		(target :: TextLabel).Text = text
	end
end

local function itemName(item: Types.Item): string
	local config = Config.Items[item.Id]
	local name = if config then Text.Get(config.DisplayNameKey) else item.Id
	return Text.Format("UI.Equipment.ItemName", name, item.Level, Text.Get("Rarity." .. item.Rarity))
end

local function newEntry(): GuiObject
	local template = entryTemplate
	local entry = if template then template:Clone() else placeholderEntry()
	entry.Visible = true
	local function bindAction(name: string, action: string)
		local target = UiBuild.get(entry, name) :: GuiButton
		target.Activated:Connect(function()
			local seed = entry:GetAttribute("Seed")
			if type(seed) == "number" then
				Remotes.EquipmentRequest:FireServer(action, seed)
			end
		end)
	end
	bindAction("EquipButton", "Equip")
	bindAction("UpgradeButton", "Upgrade")
	bindAction("SellButton", "Sell")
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
	local items = table.clone(state.Items)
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
	local countLabel = slot:FindFirstChild("CountLabel", true)
	if countLabel then
		setText(countLabel, `x{count}`)
	end
end

local function render()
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
	local slotLines = {}
	for _, slot in Config.Equipment.Slots do
		local seed = state.Equipped[slot]
		local item = seed and bySeed[seed]
		local slotName = Text.Get("Slot." .. slot)
		table.insert(
			slotLines,
			if item
				then Text.Format("UI.Equipment.SlotItem", slotName, itemName(item))
				else Text.Format("UI.Equipment.SlotEmpty", slotName)
		)
	end
	slotsLabel.Text = table.concat(slotLines, "   ")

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
		entry:SetAttribute("Seed", item.Seed)
		entry:SetAttribute("Rarity", item.Rarity)
		entry.LayoutOrder = i
		entry.Visible = true
		local config = Config.Items[item.Id]
		UiBuild.setIcon(entry, config and config.IconAssetId)
		setText(UiBuild.get(entry, "NameLabel"), itemName(item))
		setText(UiBuild.get(entry, "StatsLabel"), StatText.Format(Equipment.Stats(item)))
		local isEquipped = equipped[item.Seed] == true
		setText(
			UiBuild.get(entry, "EquipButton"),
			Text.Get(if isEquipped then "UI.Equipment.Equipped" else "UI.Equipment.Equip")
		)
		local cost = Equipment.UpgradeCost(item)
		setText(
			UiBuild.get(entry, "UpgradeButton"),
			if cost then Text.Format("UI.Equipment.Upgrade", cost) else Text.Get("UI.Equipment.MaxLevel")
		)
		local sell = UiBuild.get(entry, "SellButton") :: GuiObject
		sell.Visible = not isEquipped
		setText(sell, Text.Format("UI.Equipment.Sell", Equipment.SellValue(item)))
	end
	for i = shown + 1, #entries do
		entries[i].Visible = false
	end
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
	return table.concat(lines, "\n")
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
	if #new.Items < #old.Items then
		Sfx.Play("GoldPickup") -- satıldı
		return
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

local function bind()
	gui = UiBuild.screen("EquipmentGui", SPEC, placeholder)
	frame = UiBuild.get(gui, "EquipmentFrame")
	list = UiBuild.get(gui, "EquipmentFrame/ListFrame")
	chestsLabel = UiBuild.get(gui, "EquipmentFrame/ChestsLabel")
	slotsLabel = UiBuild.get(gui, "EquipmentFrame/SlotsLabel")
	resultLabel = UiBuild.get(gui, "EquipmentFrame/ResultLabel")
	autoSellButton = UiBuild.get(gui, "EquipmentFrame/AutoSellButton")
	resultLabel.Text = ""
	local template = list:FindFirstChild("EntryTemplate")
	if template and template:IsA("GuiObject") then
		local missing = UiBuild.missing(template, ENTRY_SPEC)
		if #missing == 0 then
			template.Visible = false
			entryTemplate = template
		else
			warn(
				`[UI] EquipmentGui EntryTemplate eksik: {table.concat(missing, ", ")}. Yer tutucu satır kullanılıyor.`
			)
		end
	end
	UiBuild.setTexts(gui, {
		OpenButton = "UI.Equipment.Open",
		["EquipmentFrame/TitleLabel"] = "UI.Equipment.Title",
		["EquipmentFrame/OpenOneButton"] = "UI.Equipment.OpenOne",
		["EquipmentFrame/OpenAllButton"] = "UI.Equipment.OpenAll",
		["EquipmentFrame/CloseButton"] = "UI.Gacha.Close",
	})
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
	local rows = {}
	for _, entry in entries do
		if entry.Visible and #rows < 8 then
			local name = UiBuild.get(entry, "NameLabel") :: TextLabel
			local stats = UiBuild.get(entry, "StatsLabel") :: TextLabel
			local equip = UiBuild.get(entry, "EquipButton") :: TextButton
			local upgrade = UiBuild.get(entry, "UpgradeButton") :: TextButton
			local sell = UiBuild.get(entry, "SellButton") :: TextButton
			table.insert(
				rows,
				`{name.Text} | {stats.Text} | {equip.Text} | {upgrade.Text} | {if sell.Visible then sell.Text else "-"}`
			)
		end
	end
	return {
		Enabled = gui.Enabled,
		Chests = chestsLabel.Text,
		AutoSell = autoSellButton.Text,
		Slots = slotsLabel.Text,
		Result = resultLabel.Text,
		ItemCount = #state.Items,
		Rows = table.concat(rows, "\n"),
	}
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
