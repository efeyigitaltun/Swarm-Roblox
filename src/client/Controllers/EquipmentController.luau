--!strict
-- Envanter ekranı (lobide, tam ekran). Solda yuva filtreleri ve item kartları, ortada oyuncunun karakteri
-- (Util/SoulStage), etrafında 6 yuva, önünde silah yuvası ve altında toplam bonus, sağda seçili item'ın ayrıntısı
-- (kuşan/çıkar, yükselt, sat). Silahlar da burada kuşanılır (run'a girilen silah; çıkarılamaz, başkasıyla değişir):
-- listesi OnboardingController'dan SetWeapons ile gelir, istek WeaponRequest. Parçalar ve yerleşim: Util/EquipmentView (Figma tasarımı, koddan kurulur).
-- Sandıklar ayrı küçük pencerededir (ChestFrame): lobide Sandık Açma bölgesine girince ya da rehberden açılır.
-- Durum sunucudan EquipmentState ile gelir; istemci sadece istek gönderir. Statlar ve fiyatlar sunucuyla aynı saf
-- modülden (Progression/Equipment) hesaplanır.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CardImages = require(ReplicatedStorage.Shared.Config.CardImages)
local Chests = require(ReplicatedStorage.Shared.Progression.Chests)
local Config = require(ReplicatedStorage.Shared.Config)
local Equipment = require(ReplicatedStorage.Shared.Progression.Equipment)
local Gacha = require(ReplicatedStorage.Shared.Progression.Gacha)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local SETTINGS = require(ReplicatedStorage.Shared.Config.SoulScreen)
local StatText = require(ReplicatedStorage.Shared.Stats.StatText)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local Types = require(ReplicatedStorage.Shared.Types)
local DesignKit = require(script.Parent.Parent.Util.DesignKit)
local EquipmentView = require(script.Parent.Parent.Util.EquipmentView)
local FullScreen = require(script.Parent.Parent.Util.FullScreen)
local LobbyMenu = require(script.Parent.Parent.Util.LobbyMenu)
local LobbyZones = require(script.Parent.Parent.Util.LobbyZones)
local Sfx = require(script.Parent.Parent.Util.Sfx)
local SoulStage = require(script.Parent.Parent.Util.SoulStage)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)

local MAX_ROWS = 100 -- listede en fazla bu kadar item gösterilir (kuşanılanlar ve en iyiler önce)
-- Otomatik satış seçenekleri, sırayla dönülür: kapalı, sonra "<nadirlik> altı".
local AUTO_SELL_CYCLE: { string } = { "None", "Rare", "Epic", "Legendary" }
local WEAPON = EquipmentView.WEAPON -- silah yuvasının ve süzgecinin adı
local STAGE_SHARE, STAGE_HEIGHT = 0.521, 0.395 -- karakterin ekrandaki yeri (yuvaların ortası, bonus panelinin üstü)
local CELL_ON, CELL_OFF = Color3.fromRGB(255, 203, 61), Color3.fromRGB(52, 40, 110)
local DIM = 0.55 -- basılamayan düğme, boş yuvanın ikonu

type State = {
	Items: { Types.Item },
	Equipped: { [string]: number },
	Chests: { [string]: number },
	AutoSell: string?,
}

local EquipmentController = {}

local localPlayer = Players.LocalPlayer :: Player
local gui: ScreenGui
local menuGui: ScreenGui
local view: EquipmentView.View
local entries: { EquipmentView.Card } = {}
local loaded = false -- ilk durum geldi mi (o ana kadar ses yok)
local state: State = { Items = {}, Equipped = {}, Chests = {}, AutoSell = nil }
local weapons: { string } = {} -- sahip olunan silahlar (evrimler hariç)
local equippedWeapon = ""
local choosingWeapon = false -- rehberin silah adımı: kuşanılı silah da onaylanabilir
local selectedSeed: number? = nil -- sağ panelde gösterilen item
local selectedWeapon: string? = nil -- ya da silah (ikisinden biri dolu)
local filterSlot: string? = nil -- nil = tümü; yuva adı ya da WEAPON
local wasOpen = false

local function itemName(item: Types.Item): string
	local config = Config.Items[item.Id]
	return if config then Text.Get(config.DisplayNameKey) else item.Id
end

local function fullName(item: Types.Item): string
	return Text.Format("UI.Equipment.ItemName", itemName(item), item.Level, Text.Get("Rarity." .. item.Rarity))
end

-- Stat adı ve görünen değeri ("Hasar", "+%5"), ada göre sıralı.
local function statRows(bonuses: Types.StatBonuses): { { Stat: string, Name: string, Value: string } }
	local rows = {}
	for stat, value in bonuses :: any do
		local name = Text.Get("Stat." .. stat)
		local line = StatText.Format({ [stat] = value } :: any)
		table.insert(rows, { Stat = stat, Name = name, Value = string.sub(line, #name + 2) })
	end
	table.sort(rows, function(a, b)
		return a.Stat < b.Stat
	end)
	return rows
end

local function cardKey(rarity: string): string
	-- Sıradan ekipmanda Uncommon yok (Config/Equipment); yine de gelirse Soul ekranının kartı kullanılır.
	return if rarity == "Uncommon" then "ui_soul_card_uncommon" else "ui_card_" .. string.lower(rarity)
end

-- Kartı (liste ya da yuva) bir item'la doldurur; item nil ise boş yuva.
local function fillCard(card: EquipmentView.Card, item: Types.Item?, slot: string?)
	local config = item and Config.Items[item.Id]
	DesignKit.setImage(card.Image, if item then cardKey(item.Rarity) else "ui_inv_card_empty")
	if item then
		EquipmentView.setIcon(card, config and config.IconAssetId)
		card.Name.Text = itemName(item)
		card.Level.Text = Text.Format("UI.Equipment.Level", item.Level)
	else
		EquipmentView.setIcon(card, SETTINGS.Images["ui_inv_i_" .. string.lower(slot or "")], true)
		card.Name.Text = if slot then Text.Get("Slot." .. slot) else ""
		card.Level.Text = ""
	end
	card.Icon.ImageTransparency = if item then 0 else DIM
	card.Name.TextColor3 = if item then Color3.new(1, 1, 1) else DesignKit.LILAC
	card.Button:SetAttribute("Weapon", nil)
	card.Button:SetAttribute("Seed", if item then item.Seed else nil)
	card.Button:SetAttribute("Rarity", if item then item.Rarity else nil)
end

local function weaponName(id: string): string
	local config = Config.Weapons[id]
	return if config then Text.Get(config.DisplayNameKey) else id
end

local function fillWeapon(card: EquipmentView.Card, id: string)
	local config = Config.Weapons[id]
	if config == nil then
		fillCard(card, nil, WEAPON)
		return
	end
	DesignKit.setImage(card.Image, cardKey(config.Rarity))
	EquipmentView.setIcon(card, CardImages.WeaponIcons[id])
	card.Icon.ImageTransparency = 0
	card.Name.Text = weaponName(id)
	card.Name.TextColor3 = Color3.new(1, 1, 1)
	card.Level.Text = Text.Get("Rarity." .. config.Rarity)
	card.Button:SetAttribute("Weapon", id)
	card.Button:SetAttribute("Seed", nil)
	card.Button:SetAttribute("Rarity", config.Rarity)
end

local render: () -> ()

local function selectItem(seed: number?)
	selectedSeed, selectedWeapon = seed, nil
	render()
end

local function selectWeapon(id: string)
	selectedSeed, selectedWeapon = nil, id
	render()
end

local function newEntry(): EquipmentView.Card
	local card = EquipmentView.entry(view)
	card.Button.Activated:Connect(function()
		local seed = card.Button:GetAttribute("Seed")
		local weapon = card.Button:GetAttribute("Weapon")
		if type(weapon) == "string" then
			selectWeapon(weapon)
		elseif type(seed) == "number" then
			selectItem(seed)
		end
	end)
	return card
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

local function setDim(button: TextButton, dim: boolean)
	button:SetAttribute("Blocked", dim)
	for _, object in button:GetDescendants() do
		if object:IsA("ImageLabel") then
			object.ImageTransparency = if dim then DIM else 0
		end
	end
end

-- Silah ayrıntısı: açıklama ve kuşan düğmesi; seviye, stat, yükseltme ve satış yok.
local function renderWeaponDetail(id: string)
	local config = Config.Weapons[id]
	view.Empty.Visible = config == nil
	view.DetailContent.Visible = config ~= nil
	if config == nil then
		return
	end
	-- Uncommon'ın hero görseli yok; başlangıç silahları Common.
	local hero = "ui_inv_hero_" .. string.lower(config.Rarity)
	DesignKit.setImage(view.Hero, if SETTINGS.Images[hero] then hero else "ui_inv_hero_common")
	view.HeroIcon.Image = CardImages.WeaponIcons[id] or SETTINGS.Images.ui_i_bag
	view.Name.Text = weaponName(id)
	view.Name.TextColor3 = SETTINGS.RarityColors[config.Rarity]
	view.Level.Text =
		Text.Format("UI.Equipment.WeaponDetail", Text.Get("Rarity." .. config.Rarity), Text.Get("Slot.Weapon"))
	view.Description.Text = Text.Get(config.DescriptionKey)
	view.NextLevel.Text = ""
	for _, row in view.StatRows do
		row.Frame.Visible = false
	end
	local fixed = id == equippedWeapon and not choosingWeapon
	view.Equip.Text = Text.Get(if fixed then "UI.Equipment.Equipped" else "UI.Equipment.Equip")
	setDim(view.Equip, fixed)
end

local function renderDetail(item: Types.Item?, isEquipped: boolean)
	view.LevelBar.Visible = selectedWeapon == nil
	view.Description.Visible = selectedWeapon ~= nil
	view.Upgrade.Visible = selectedWeapon == nil
	view.Sell.Visible = selectedWeapon == nil and not isEquipped
	if selectedWeapon then
		renderWeaponDetail(selectedWeapon)
		return
	end
	view.Empty.Visible = item == nil
	view.DetailContent.Visible = item ~= nil
	if item == nil then
		return
	end
	local config = Config.Items[item.Id]
	local maxLevel = Config.Equipment.MaxLevel
	DesignKit.setImage(view.Hero, "ui_inv_hero_" .. string.lower(item.Rarity))
	-- Eşya görseli yoksa büyük alanda envanter çantası durur.
	local hasIcon = config ~= nil and config.IconAssetId ~= "rbxassetid://0"
	view.HeroIcon.Image = if hasIcon then config.IconAssetId else SETTINGS.Images.ui_i_bag
	view.Name.Text = itemName(item)
	view.Name.TextColor3 = SETTINGS.RarityColors[item.Rarity]
	local slotName = if config then Text.Get("Slot." .. config.Slot) else ""
	view.Level.Text = Text.Format("UI.Equipment.DetailLevel", item.Level, Text.Get("Rarity." .. item.Rarity), slotName)
	for index, cell in view.LevelCells do
		cell.BackgroundColor3 = if index <= item.Level then CELL_ON else CELL_OFF
	end

	-- Şimdiki ve bir sonraki seviyenin değerleri yan yana.
	local canGrow = item.Level < maxLevel
	view.NextLevel.Text = if canGrow then Text.Format("UI.Equipment.NextLevel", item.Level + 1) else ""
	local now = statRows(Equipment.Stats(item))
	local grown = table.clone(item)
	grown.Level = math.min(item.Level + 1, maxLevel)
	local later = statRows(Equipment.Stats(grown))
	for index, row in view.StatRows do
		local stat = now[index]
		row.Frame.Visible = stat ~= nil
		if stat then
			row.Name.Text = stat.Name
			row.Now.Text = stat.Value
			row.Arrow.Text = if canGrow then "›" else ""
			row.Next.Text = if canGrow and later[index] then later[index].Value else ""
		end
	end

	setDim(view.Equip, false)
	view.Equip.Text = Text.Get(if isEquipped then "UI.Equipment.Unequip" else "UI.Equipment.Equip")
	local cost = Equipment.UpgradeCost(item)
	view.Upgrade.Text = if cost
		then Text.Format("UI.Equipment.Upgrade", DesignKit.number(cost))
		else Text.Get("UI.Equipment.MaxLevel")
	setDim(view.Upgrade, cost == nil)
	view.Sell.Text = Text.Format("UI.Equipment.Sell", DesignKit.number(Equipment.SellValue(item)))
end

local function renderMoney()
	view.GoldLabel.Text = DesignKit.number(tonumber(localPlayer:GetAttribute("Gold")) or 0)
	view.TicketsLabel.Text = DesignKit.number(tonumber(localPlayer:GetAttribute("RollTickets")) or 0)
end

local function renderChest()
	local parts = {}
	for _, id in Chests.Order() do
		local count = state.Chests[id]
		if count and count > 0 then
			table.insert(parts, `{count} {Text.Get("Rarity." .. Config.Chests.Types[id].Rarity)}`)
		end
	end
	view.ChestCount.Text = if #parts > 0
		then Text.Format("UI.Equipment.Chests", table.concat(parts, ", "))
		else Text.Get("UI.Equipment.NoChests")
	setDim(view.OpenOne, #parts == 0)
	setDim(view.OpenAll, #parts == 0)
	view.AutoSell.Text = if state.AutoSell
		then Text.Format("UI.Equipment.AutoSell", Text.Get("Rarity." .. state.AutoSell))
		else Text.Get("UI.Equipment.AutoSellOff")
end

local function renderBonus(equippedItems: { Types.Item })
	local rows = if #equippedItems > 0 then statRows(Equipment.Total(equippedItems)) else {}
	view.BonusEmpty.Visible = #rows == 0
	for index, cell in view.BonusCells do
		local row = rows[index]
		cell.Frame.Visible = row ~= nil
		if row then
			cell.Name.Text = row.Name
			cell.Value.Text = row.Value
		end
	end
end

function render()
	renderChest()
	renderMoney()

	local bySeed: { [number]: Types.Item } = {}
	for _, item in state.Items do
		bySeed[item.Seed] = item
	end
	local equipped = equippedSet()
	local items = sortedItems(equipped)
	-- Silahlar listenin başında; kuşanılan ilk.
	local shownWeapons: { string } = {}
	if filterSlot == nil or filterSlot == WEAPON then
		for _, id in weapons do
			if id == equippedWeapon then
				table.insert(shownWeapons, 1, id)
			else
				table.insert(shownWeapons, id)
			end
		end
	end
	if selectedWeapon and table.find(weapons, selectedWeapon) == nil then
		selectedWeapon = nil
	end
	if selectedWeapon == nil and (selectedSeed == nil or bySeed[selectedSeed] == nil) then
		-- İlk açılış ya da seçili item satıldı.
		selectedSeed = if items[1] then items[1].Seed else nil
		selectedWeapon = if items[1] then nil else shownWeapons[1]
	end

	-- Yuvalar ve toplam bonus.
	local equippedItems = {}
	for slot, card in view.Slots do
		if slot == WEAPON then
			fillWeapon(card, equippedWeapon)
			card.Selected.Enabled = selectedWeapon ~= nil and selectedWeapon == equippedWeapon
			continue
		end
		local seed = state.Equipped[slot]
		local item = if seed then bySeed[seed] else nil
		if item then
			table.insert(equippedItems, item)
		end
		fillCard(card, item, slot)
		card.Selected.Enabled = item ~= nil and item.Seed == selectedSeed
	end
	renderBonus(equippedItems)

	for id, filter in view.Filters do
		local on = id == (filterSlot or "All")
		DesignKit.setImage(filter.Image, if on then "ui_inv_filter_on" else "ui_inv_filter_off")
		local label = filter.Image.Parent and filter.Image.Parent:FindFirstChild("TitleLabel")
		if label and label:IsA("TextLabel") then
			label.TextColor3 = if on then Color3.new(1, 1, 1) else DesignKit.LILAC
		end
	end

	-- Kartlar.
	local shown = math.min(#shownWeapons + #items, MAX_ROWS)
	for i = 1, shown do
		local entry = entries[i]
		if entry == nil then
			entry = newEntry()
			entries[i] = entry
		end
		entry.Button.LayoutOrder = i
		entry.Button.Visible = true
		local weapon = shownWeapons[i]
		if weapon then
			fillWeapon(entry, weapon)
			entry.Check.Visible = weapon == equippedWeapon
			entry.Selected.Enabled = weapon == selectedWeapon
		else
			local item = items[i - #shownWeapons]
			fillCard(entry, item, nil)
			entry.Check.Visible = equipped[item.Seed] == true
			entry.Selected.Enabled = item.Seed == selectedSeed
		end
	end
	for i = shown + 1, #entries do
		entries[i].Button.Visible = false
	end
	view.CountLabel.Text = Text.Format("UI.Equipment.Count", #shownWeapons + #items)

	renderDetail(
		if selectedSeed then bySeed[selectedSeed] else nil,
		selectedSeed ~= nil and equipped[selectedSeed] == true
	)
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
		view.ChestResult.Text = describeOpened(payload.Opened)
	end
	local look = {}
	for _, item in state.Items do
		local config = Config.Items[item.Id]
		if config and state.Equipped[config.Slot] == item.Seed then
			table.insert(look, item.Id)
		end
	end
	SoulStage.SetLook(look)
	render()
end

local function onVisible()
	local open = view.Root.Visible
	if open == wasOpen then
		return
	end
	wasOpen = open
	if open then
		view.Chest.Visible = false
		FullScreen.Enter(gui)
		SoulStage.SetShare(STAGE_SHARE, STAGE_HEIGHT)
		SoulStage.Open()
		render()
	else
		SoulStage.Close()
		FullScreen.Leave(gui)
	end
end

local function updateRole()
	local lobby = ReplicatedStorage:GetAttribute("ServerRole") ~= "Run"
	if not lobby then
		view.Root.Visible = false
		view.Chest.Visible = false
	end
	gui.Enabled = lobby
	menuGui.Enabled = lobby
end

local function slotOf(seed: number): string?
	for slot, equippedSeed in state.Equipped do
		if equippedSeed == seed then
			return slot
		end
	end
	return nil
end

local function request(action: string, value: any?)
	Remotes.EquipmentRequest:FireServer(action, value)
end

local function bind()
	gui = UiBuild.make("ScreenGui", {
		Name = "EquipmentGui",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}) :: ScreenGui
	-- Menü düğmesi kendi ekranında: envanter açıkken gizlenir.
	menuGui = UiBuild.make("ScreenGui", { Name = "EquipmentMenuGui", ResetOnSpawn = false }) :: ScreenGui
	local openButton = LobbyMenu.button(menuGui, "Inventory")
	view = EquipmentView.build(gui)
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	menuGui.Parent = playerGui
	gui.Parent = playerGui

	UiBuild.setText(openButton, "UI.Equipment.Open")
	UiBuild.setText(view.EquipmentLabel, "UI.Soul.EquipmentTab")
	UiBuild.setText(view.SoulLabel, "UI.Soul.Open")
	UiBuild.setText(view.FilterAllLabel, "UI.Equipment.All")
	UiBuild.setText(view.BonusTitle, "UI.Equipment.TotalTitle")
	UiBuild.setText(view.BonusEmpty, "UI.Equipment.NoBonus")
	UiBuild.setText(view.Empty, "UI.Equipment.NothingSelected")
	UiBuild.setText(view.CloseButton, "UI.Gacha.Exit")
	UiBuild.setText(view.ChestTitle, "UI.Lobby.Zone.Chests")
	UiBuild.setText(view.OpenOne, "UI.Equipment.OpenOne")
	UiBuild.setText(view.OpenAll, "UI.Equipment.OpenAll")

	for id, filter in view.Filters do
		filter.Button.Activated:Connect(function()
			filterSlot = if id == "All" then nil else id
			render()
		end)
	end
	-- Yuvaya tıklayınca kuşanılan item seçilir ve liste o yuvaya süzülür.
	for slot, card in view.Slots do
		card.Button.Activated:Connect(function()
			filterSlot = slot
			if slot == WEAPON then
				selectWeapon(equippedWeapon)
			elseif state.Equipped[slot] then
				selectItem(state.Equipped[slot])
			else
				render()
			end
		end)
	end

	view.Equip.Activated:Connect(function()
		if selectedWeapon then
			if not view.Equip:GetAttribute("Blocked") then
				Remotes.WeaponRequest:FireServer("Equip", selectedWeapon)
			end
			return
		end
		local seed = selectedSeed
		if seed == nil then
			return
		end
		local slot = slotOf(seed)
		if slot then
			request("Unequip", slot)
		else
			request("Equip", seed)
		end
	end)
	view.Upgrade.Activated:Connect(function()
		if selectedSeed and not view.Upgrade:GetAttribute("Blocked") then
			request("Upgrade", selectedSeed)
		end
	end)
	view.Sell.Activated:Connect(function()
		if selectedSeed then
			request("Sell", selectedSeed)
		end
	end)
	view.OpenOne.Activated:Connect(function()
		request("OpenOne")
	end)
	view.OpenAll.Activated:Connect(function()
		request("OpenAll")
	end)
	view.AutoSell.Activated:Connect(function()
		local index = table.find(AUTO_SELL_CYCLE, state.AutoSell or "None") or 1
		request("AutoSell", AUTO_SELL_CYCLE[index % #AUTO_SELL_CYCLE + 1])
	end)
	view.ChestClose.Activated:Connect(function()
		view.Chest.Visible = false
	end)

	openButton.Activated:Connect(function()
		view.Root.Visible = true
	end)
	for _, close in { view.CloseButton, view.PhoneCloseButton } do
		close.Activated:Connect(function()
			view.Root.Visible = false
		end)
	end
	-- Soul'lar sekmesi: bu ekran kapanır, Soul ekranı açılır.
	view.SoulTab.Activated:Connect(function()
		view.Root.Visible = false
		local screen = playerGui:FindFirstChild("GachaGui")
		local target = screen and screen:FindFirstChild("GachaFrame")
		if target and target:IsA("GuiObject") then
			target.Visible = true
		end
	end)
	view.Root:GetPropertyChangedSignal("Visible"):Connect(onVisible)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		EquipmentView.layout(gui, view)
	end)
	EquipmentView.layout(gui, view)
	-- Rehber kutusu sandık penceresinin altında kalmasın (OnboardingController).
	view.Chest:GetPropertyChangedSignal("Visible"):Connect(function()
		localPlayer:SetAttribute("ChestWindowOpen", view.Chest.Visible)
	end)
	LobbyZones.watch("zone_inventory", view.Root, true)
	LobbyZones.watch("zone_chests", view.Chest)
end

-- Sahip olunan ve kuşanılan silah (OnboardingController, sunucunun TutorialState'inden). choosing: rehberin silah
-- adımı; seçim yapılınca ekran kapanır ve rehber devam eder.
function EquipmentController.SetWeapons(
	_self: typeof(EquipmentController),
	owned: { string },
	equipped: string,
	choosing: boolean
)
	local changed = equippedWeapon ~= "" and equippedWeapon ~= equipped
	local chosen = choosingWeapon and not choosing
	weapons, equippedWeapon, choosingWeapon = owned, equipped, choosing
	if view == nil then
		return -- Init çizer
	end
	if changed then
		Sfx.Play("EquipItem")
	end
	if chosen and filterSlot == WEAPON then
		view.Root.Visible = false
	end
	render()
end

-- Ekranı silahlar süzülü açar (rehberin "Silah seç" düğmesi).
function EquipmentController.OpenWeapons(_self: typeof(EquipmentController))
	filterSlot = WEAPON
	selectWeapon(equippedWeapon)
	view.Root.Visible = true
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
		if entry.Button.Visible and #cards < 8 then
			table.insert(cards, `{entry.Name.Text} ({entry.Button:GetAttribute("Rarity")})`)
		end
	end
	local total = {}
	for _, cell in view.BonusCells do
		if cell.Frame.Visible then
			table.insert(total, `{cell.Name.Text} {cell.Value.Text}`)
		end
	end
	return {
		Enabled = gui.Enabled,
		Chests = view.ChestCount.Text,
		AutoSell = view.AutoSell.Text,
		Slots = table.concat(slotLines, "   "),
		Total = table.concat(total, "\n"),
		Filter = filterSlot or "All",
		Result = view.ChestResult.Text,
		ItemCount = #state.Items,
		Weapon = weaponName(equippedWeapon),
		Cards = table.concat(cards, "\n"),
		Selected = if view.DetailContent.Visible
			then `{view.Name.Text} | {view.Level.Text} | {view.Equip.Text} | {view.Upgrade.Text} | {if view.Sell.Visible
				then view.Sell.Text
				else "-"}`
			else view.Empty.Text,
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
	localPlayer:GetAttributeChangedSignal("Gold"):Connect(renderMoney)
	localPlayer:GetAttributeChangedSignal("RollTickets"):Connect(renderMoney)
	ReplicatedStorage:GetAttributeChangedSignal("ServerRole"):Connect(updateRole)
	updateRole()
end

function EquipmentController:Start() end

return EquipmentController
