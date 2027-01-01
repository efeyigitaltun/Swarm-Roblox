--!strict
-- Envanter penceresi (lobide). Solda yuva filtreleri ve item kartları, ortada oyuncunun karakteri
-- (Util/SoulStage), etrafında 6 yuva, önünde silah yuvası ve altında toplam bonus, sağda seçili item'ın ayrıntısı
-- (kuşan/çıkar, yükselt, sat). Aynı item ya da silah tek kartta birikir ("x5"); yükseltmek altın ve kopya ister. Yuvadaki göz: item kuşanılı kalır, karakterde görünmez. Silahlar da burada kuşanılır (run'a girilen silah; çıkarılamaz, başkasıyla değişir):
-- kuşanılan silah OnboardingController'dan SetWeapons ile, sahip olunanlar ve seviyeleri EquipmentState ile gelir, istek WeaponRequest. Parçalar ve yerleşim: Util/EquipmentView (Figma tasarımı, koddan kurulur).
-- Sandıklar ayrı ekrandadır: ChestController.
-- Durum sunucudan EquipmentState ile gelir; istemci sadece istek gönderir. Statlar ve fiyatlar sunucuyla aynı saf
-- modülden (Progression/Equipment) hesaplanır.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CardImages = require(ReplicatedStorage.Shared.Config.CardImages)
local Config = require(ReplicatedStorage.Shared.Config)
local Equipment = require(ReplicatedStorage.Shared.Progression.Equipment)
local Gacha = require(ReplicatedStorage.Shared.Progression.Gacha)
local ItemLook = require(ReplicatedStorage.Shared.ItemLook)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local StatText = require(ReplicatedStorage.Shared.Stats.StatText)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local Types = require(ReplicatedStorage.Shared.Types)
local WeaponLevel = require(ReplicatedStorage.Shared.Progression.WeaponLevel)
local DesignKit = require(script.Parent.Parent.Util.DesignKit)
local EquipmentView = require(script.Parent.Parent.Util.EquipmentView)
local FullScreen = require(script.Parent.Parent.Util.FullScreen)
local LobbyMenu = require(script.Parent.Parent.Util.LobbyMenu)
local LobbyZones = require(script.Parent.Parent.Util.LobbyZones)
local Sfx = require(script.Parent.Parent.Util.Sfx)
local SoulStage = require(script.Parent.Parent.Util.SoulStage)
local TabSlide = require(script.Parent.Parent.Util.TabSlide)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)

local MAX_ROWS = 100 -- listede en fazla bu kadar item gösterilir (kuşanılanlar ve en iyiler önce)
local SELL_GUARD = 1 -- sn; son kopya satılınca item'ın kendisi yanlışlıkla satılmasın diye düğme bu kadar bekler
local COPIES_OK, COPIES_MISSING = Color3.fromRGB(150, 235, 140), Color3.fromRGB(255, 140, 130)
local WEAPON = EquipmentView.WEAPON -- silah yuvasının ve süzgecinin adı

type State = {
	Items: { Types.Item },
	Weapons: { [string]: Types.WeaponProgress },
	Equipped: { [string]: number },
	Hidden: { [string]: boolean },
}

type StatLine = { Stat: string, Name: string, Value: string }

local EquipmentController = {}

local localPlayer = Players.LocalPlayer :: Player
local gui: ScreenGui
local menuGui: ScreenGui
local view: EquipmentView.View
local entries: { EquipmentView.Card } = {}
local loaded = false -- ilk durum geldi mi (o ana kadar ses yok)
local state: State = { Items = {}, Weapons = {}, Equipped = {}, Hidden = {} }
local weapons: { string } = {} -- sahip olunan silahlar (evrimler hariç)
local equippedWeapon = ""
local choosingWeapon = false -- rehberin silah adımı: kuşanılı silah da onaylanabilir
local selectedSeed: number? = nil -- sağ panelde gösterilen item
local selectedWeapon: string? = nil -- ya da silah (ikisinden biri dolu)
local filterSlot: string? = nil -- nil = tümü; yuva adı ya da WEAPON
local wasOpen = false
local copySoldAt = 0 -- son kopya satışının anı (SELL_GUARD)

local function itemName(item: Types.Item): string
	local config = Config.Items[item.Id]
	return if config then Text.Get(config.DisplayNameKey) else item.Id
end

local function fullName(item: Types.Item): string
	return Text.Format("UI.Equipment.ItemName", itemName(item), item.Level, Text.Get("Rarity." .. item.Rarity))
end

-- Stat adı ve görünen değeri ("Hasar", "+%5"), ada göre sıralı.
local function statRows(bonuses: Types.StatBonuses): { StatLine }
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

-- Kartı (liste ya da yuva) bir item'la doldurur; item nil ise boş yuva.
local function fillCard(card: EquipmentView.Card, item: Types.Item?, slot: string?)
	local config = item and Config.Items[item.Id]
	local glyph = if config then config.Slot else slot
	EquipmentView.setCard(
		card,
		if item then item.Rarity else nil,
		if config then config.IconAssetId else nil,
		if item then Text.Format("UI.Equipment.LevelShort", item.Level) else "",
		if glyph then "ui_inv_i_" .. string.lower(glyph) else nil
	)
	EquipmentView.setCount(card, if item then item.Copies + 1 else 0)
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
	local progress = WeaponLevel.Get(state.Weapons, id)
	EquipmentView.setCard(
		card,
		config.Rarity,
		CardImages.WeaponIcons[id],
		Text.Format("UI.Equipment.LevelShort", progress.Level),
		"ui_inv_i_weapon",
		weaponName(id)
	)
	EquipmentView.setCount(card, progress.Copies + 1)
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

local function showHero(rarity: string, icon: string?, name: string, line: string)
	local tone = DesignKit.RARITY_EDGE[rarity]
	view.Halo.ImageColor3 = tone.Bottom
	view.HeroIcon.Image = icon or ""
	view.Name.Text = name
	view.Level.Text = line
	view.Level.TextColor3 = tone.Top
end

local function setPrice(button: TextButton, price: number?)
	local holder = button:FindFirstChild("PriceFrame") :: Frame
	holder.Visible = price ~= nil
	local label = holder:FindFirstChild("PriceLabel") :: TextLabel
	label.Text = if price then DesignKit.number(price) else ""
end

-- Yükselt düğmesi ve istediği kopya. cost nil: en üst seviye.
local function renderUpgrade(cost: number?, copies: number, needed: number)
	view.Upgrade.Text = Text.Get(if cost then "UI.Soul.UpgradeShort" else "UI.Equipment.MaxLevel")
	setPrice(view.Upgrade, cost)
	view.Copies.Visible = cost ~= nil
	view.Copies.Text = if needed > 0
		then Text.Format("UI.Equipment.Copies", copies, needed)
		else Text.Get("UI.Equipment.NoCopies")
	view.Copies.TextColor3 = if copies >= needed then COPIES_OK else COPIES_MISSING
	DesignKit.setEnabled(view.Upgrade, cost ~= nil and copies >= needed)
end

-- Şimdiki ve (varsa) bir sonraki seviyenin değerleri yan yana.
local function renderStats(now: { StatLine }, later: { StatLine }?)
	for index, row in view.StatRows do
		local stat = now[index]
		row.Frame.Visible = stat ~= nil
		if stat then
			local grown = later and later[index]
			row.Name.Text = stat.Name
			row.Arrow.Text = if grown then "›" else ""
			row.Next.Text = if grown then grown.Value else ""
			row.Now.Position = UDim2.fromOffset(if grown then 366 else 472, 27)
			row.Now.Text = stat.Value
		end
	end
end

-- Silah ayrıntısı: kalıcı hasar bonusu, açıklama, yükselt ve kuşan; satış yok.
local function renderWeaponDetail(id: string)
	local config = Config.Weapons[id]
	view.Empty.Visible = config == nil
	view.DetailContent.Visible = config ~= nil
	if config == nil then
		return
	end
	local progress = WeaponLevel.Get(state.Weapons, id)
	showHero(
		config.Rarity,
		CardImages.WeaponIcons[id],
		weaponName(id),
		Text.Format(
			"UI.Equipment.DetailLevel",
			progress.Level,
			Text.Get("Rarity." .. config.Rarity),
			Text.Get("Slot.Weapon")
		)
	)
	view.Description.Text = Text.Get(config.DescriptionKey)
	local cost = WeaponLevel.UpgradeCost(id, progress.Level)
	local function line(level: number): { StatLine }
		return {
			{
				Stat = "Damage",
				Name = Text.Get("Stat.Damage"),
				Value = StatText.Value("Damage", WeaponLevel.Bonus(level)),
			},
		}
	end
	renderStats(line(progress.Level), if cost then line(progress.Level + 1) else nil)
	renderUpgrade(cost, progress.Copies, WeaponLevel.CopiesNeeded(id, progress.Level))
	local fixed = id == equippedWeapon and not choosingWeapon
	view.EquipWide.Text = Text.Get(if fixed then "UI.Equipment.Equipped" else "UI.Equipment.Equip")
	DesignKit.setEnabled(view.EquipWide, not fixed)
end

local function renderDetail(item: Types.Item?, isEquipped: boolean)
	local isWeapon = selectedWeapon ~= nil
	view.Description.Visible = isWeapon
	view.Equip.Visible = not isWeapon
	view.Sell.Visible = not isWeapon
	view.EquipWide.Visible = isWeapon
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
	local slotName = if config then Text.Get("Slot." .. config.Slot) else ""
	showHero(
		item.Rarity,
		if config then config.IconAssetId else nil,
		itemName(item),
		Text.Format("UI.Equipment.DetailLevel", item.Level, Text.Get("Rarity." .. item.Rarity), slotName)
	)
	local cost = Equipment.UpgradeCost(item)
	local grown = table.clone(item)
	grown.Level += 1
	renderStats(statRows(Equipment.Stats(item)), if cost then statRows(Equipment.Stats(grown)) else nil)
	renderUpgrade(cost, item.Copies, Equipment.CopiesNeeded(item.Rarity, item.Level))

	view.Equip.Text = Text.Get(if isEquipped then "UI.Equipment.Unequip" else "UI.Equipment.Equip")
	-- Yedek kopya varken düğme kopya satar; kalmayınca item'ın kendisini (kuşanılan item satılamaz).
	local spare = item.Copies > 0
	view.Sell.Text = Text.Get(if spare then "UI.Equipment.SellCopy" else "UI.Equipment.SellShort")
	setPrice(view.Sell, if spare then Equipment.CopyValue(item.Rarity) else Equipment.SellValue(item))
	DesignKit.setEnabled(view.Sell, spare or not isEquipped)
end

local function renderMoney()
	view.GoldLabel.Text = DesignKit.number(tonumber(localPlayer:GetAttribute("Gold")) or 0)
end

function render()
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
			card.Selected.Visible = selectedWeapon ~= nil and selectedWeapon == equippedWeapon
			continue
		end
		local seed = state.Equipped[slot]
		local item = if seed then bySeed[seed] else nil
		if item then
			table.insert(equippedItems, item)
		end
		fillCard(card, item, slot)
		card.Selected.Visible = item ~= nil and item.Seed == selectedSeed
	end
	EquipmentView.setBonus(view, if #equippedItems > 0 then statRows(Equipment.Total(equippedItems)) else {})
	for slot, eye in view.Eyes do
		-- Karakterde görünmeyen nadirlikte gizlenecek bir şey yok.
		local worn = if state.Equipped[slot] then bySeed[state.Equipped[slot]] else nil
		eye.Button.Visible = worn ~= nil and ItemLook.IsVisible(worn.Id)
		DesignKit.setImage(eye.Image, if state.Hidden[slot] then "ui_g_eye_off" else "ui_g_eye")
		eye.Image.BackgroundTransparency = 1
	end

	for id, filter in view.Filters do
		EquipmentView.setFilter(filter, id == (filterSlot or "All"))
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
			entry.Selected.Visible = weapon == selectedWeapon
		else
			local item = items[i - #shownWeapons]
			fillCard(entry, item, nil)
			entry.Check.Visible = equipped[item.Seed] == true
			entry.Selected.Visible = item.Seed == selectedSeed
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

-- Yeni durumu eskisiyle karşılaştırıp olan işin sesini çalar (sunucu kabul ettiyse durum değişir).
local function playChange(old: State, new: State)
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
	for id, progress in new.Weapons do
		if old.Weapons[id] and progress.Level > old.Weapons[id].Level then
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
		Weapons = if type(payload.Weapons) == "table" then payload.Weapons else {},
		Equipped = if type(payload.Equipped) == "table" then payload.Equipped else {},
		Hidden = if type(payload.Hidden) == "table" then payload.Hidden else {},
	}
	if loaded and type(payload.Opened) ~= "table" then
		playChange(old, state)
	end
	loaded = true
	weapons = {}
	for id in state.Weapons do
		table.insert(weapons, id)
	end
	table.sort(weapons, function(a, b)
		local ra, rb = Gacha.Rank(Config.Weapons[a].Rarity), Gacha.Rank(Config.Weapons[b].Rarity)
		return if ra ~= rb then ra > rb else a < b
	end)
	local look = {}
	for _, item in state.Items do
		local config = Config.Items[item.Id]
		if config and state.Equipped[config.Slot] == item.Seed and not state.Hidden[config.Slot] then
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
		SoulStage.Open(view.Stage)
		render()
	else
		SoulStage.Close()
	end
end

local function updateRole()
	local lobby = ReplicatedStorage:GetAttribute("ServerRole") ~= "Run"
	if not lobby then
		view.Root.Visible = false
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
	FullScreen.Bind(gui, view.Root)
	gui.Parent = playerGui

	UiBuild.setText(openButton, "UI.Equipment.Open")
	UiBuild.setText(view.Title, "UI.Equipment.Open")
	UiBuild.setText(view.EquipmentLabel, "UI.Soul.EquipmentTab")
	UiBuild.setText(view.SoulLabel, "UI.Soul.Open")
	UiBuild.setText(view.FilterAllLabel, "UI.Equipment.All")
	UiBuild.setText(view.BonusEmpty, "UI.Equipment.NoBonus")
	UiBuild.setText(view.Empty, "UI.Equipment.NothingSelected")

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

	for slot, eye in view.Eyes do
		eye.Button.Activated:Connect(function()
			request("Hide", slot)
		end)
	end

	view.EquipWide.Activated:Connect(function()
		if selectedWeapon and not view.EquipWide:GetAttribute("Blocked") then
			Remotes.WeaponRequest:FireServer("Equip", selectedWeapon)
		end
	end)
	view.Equip.Activated:Connect(function()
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
		if view.Upgrade:GetAttribute("Blocked") then
			return
		end
		if selectedWeapon then
			request("UpgradeWeapon", selectedWeapon)
		elseif selectedSeed then
			request("Upgrade", selectedSeed)
		end
	end)
	view.Sell.Activated:Connect(function()
		if selectedSeed == nil or view.Sell:GetAttribute("Blocked") then
			return
		end
		for _, item in state.Items do
			if item.Seed == selectedSeed then
				if item.Copies > 0 then
					copySoldAt = os.clock()
					request("SellCopy", selectedSeed)
				elseif os.clock() - copySoldAt > SELL_GUARD then
					request("Sell", selectedSeed)
				end
				return
			end
		end
	end)
	openButton.Activated:Connect(function()
		view.Root.Visible = true
	end)
	view.CloseButton.Activated:Connect(function()
		view.Root.Visible = false
	end)
	-- Soul'lar sekmesi: bu ekranın parçaları kenarlara kayar, karakter Soul ekranına süzülür.
	view.SoulTab.Activated:Connect(function()
		local screen = playerGui:FindFirstChild("GachaGui")
		local target = screen and screen:FindFirstChild("GachaFrame")
		if target and target:IsA("GuiObject") then
			TabSlide.go(view.Root, target)
		end
	end)
	view.Root:GetPropertyChangedSignal("Visible"):Connect(onVisible)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		EquipmentView.layout(gui)
	end)
	EquipmentView.layout(gui)
	LobbyZones.watch("zone_inventory", view.Root, true)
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
	if next(state.Weapons) == nil then
		weapons = owned -- EquipmentState henüz gelmedi
	end
	equippedWeapon, choosingWeapon = equipped, choosing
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
			table.insert(
				cards,
				`{entry.Button:GetAttribute("Seed") or entry.Button:GetAttribute("Weapon")} ({entry.Button:GetAttribute(
					"Rarity"
				)}) {entry.Level.Text} {if entry.Count then entry.Count.Text else ""}`
			)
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
		Slots = table.concat(slotLines, "   "),
		Total = table.concat(total, "\n"),
		Filter = filterSlot or "All",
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
	ReplicatedStorage:GetAttributeChangedSignal("ServerRole"):Connect(updateRole)
	updateRole()
end

function EquipmentController:Start() end

return EquipmentController
