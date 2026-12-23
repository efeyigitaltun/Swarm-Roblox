--!strict
-- Envanter ekranının parçalarını kurar (Figma "Envanter v8"). Mantık EquipmentController'da, yardımcılar Util/DesignKit.
--   EquipmentFrame (tam ekran): solda item listesi, ortada karakter (Util/SoulStage), 6 ekipman yuvası ve
--   silah yuvası, altında toplam bonus,
--   sağda seçili item. ChestFrame: Sandık Açma bölgesinin küçük penceresi.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local SETTINGS = require(ReplicatedStorage.Shared.Config.SoulScreen)
local DesignKit = require(script.Parent.DesignKit)
local UiBuild = require(script.Parent.UiBuild)

local make = UiBuild.make
local at, frame, image, hit = DesignKit.at, DesignKit.frame, DesignKit.image, DesignKit.hit
local YELLOW, LILAC = DesignKit.YELLOW, DesignKit.LILAC
local GREEN = Color3.fromRGB(141, 245, 130)
local ink = SETTINGS.RarityInk

-- Listedeki süzgeçler, soldan sağa 4 + 4.
local WEAPON = "Weapon"
local FILTERS = { "All", WEAPON, table.unpack(Config.Equipment.Slots) }

-- Yuvaların yeri: PC ve telefon (sol üst köşe, tasarım pikseli). Karakterin iki yanında yay çizer.
local SLOT_PLACES: { [string]: { any } } = {
	Head = { at(594, 170, 1), at(260, 30, 0.493) },
	Body = { at(560, 355, 1), at(246, 113, 0.493) },
	Hands = { at(594, 540, 1), at(260, 196, 0.493) },
	Amulet = { at(1268, 170, 1), at(554, 30, 0.493) },
	Ring = { at(1302, 355, 1), at(568, 113, 0.493) },
	Feet = { at(1268, 540, 1), at(554, 196, 0.493) },
	-- Karakterin önünde, kaidenin üstünde: iki yan simetrik kalır.
	Weapon = { at(942, 672, 0.85), at(412, 220, 0.42) },
}

export type Card = {
	Button: TextButton,
	Image: ImageLabel,
	Icon: ImageLabel,
	Level: TextLabel,
	Name: TextLabel,
	Check: ImageLabel,
	Selected: UIStroke,
}
export type StatRow = { Frame: Frame, Name: TextLabel, Now: TextLabel, Next: TextLabel, Arrow: TextLabel }
export type Filter = { Frame: Frame, Button: TextButton, Image: ImageLabel }
export type View = {
	Root: Frame,
	EquipmentLabel: TextLabel,
	SoulTab: TextButton,
	SoulLabel: TextLabel,
	TicketsLabel: TextLabel,
	GoldLabel: TextLabel,
	Filters: { [string]: Filter }, -- "All", "Weapon" ve yuvalar
	FilterAllLabel: TextLabel,
	List: ScrollingFrame,
	CountLabel: TextLabel,
	Slots: { [string]: Card }, -- yuvalar ve "Weapon"
	DetailContent: Frame,
	Hero: ImageLabel,
	HeroIcon: ImageLabel,
	Name: TextLabel,
	Level: TextLabel,
	LevelBar: Frame,
	LevelCells: { Frame },
	Description: TextLabel, -- silahın açıklaması (ekipmanda gizli)
	NextLevel: TextLabel,
	StatRows: { StatRow },
	Empty: TextLabel,
	Upgrade: TextButton,
	Equip: TextButton,
	Sell: TextButton,
	Bonus: Frame,
	BonusTitle: TextLabel,
	BonusCells: { { Frame: Frame, Name: TextLabel, Value: TextLabel } },
	BonusEmpty: TextLabel,
	CloseButton: TextButton,
	PhoneCloseButton: TextButton,
	Chest: Frame,
	ChestTitle: TextLabel,
	ChestCount: TextLabel,
	ChestResult: TextLabel,
	OpenOne: TextButton,
	OpenAll: TextButton,
	AutoSell: TextButton,
	ChestClose: TextButton,
}

local EquipmentView = {}
EquipmentView.GREEN = GREEN
EquipmentView.WEAPON = WEAPON

local kit = DesignKit.new()
local group, text = kit.group, kit.text

-- Kart: her boyda aynı görünsün diye içi orana göre yerleşir. textSize: tasarımdaki yazı boyu.
local function newCard(name: string, parent: Instance, textSize: number): Card
	local button = make("TextButton", {
		Name = name,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Text = "",
	}, parent) :: TextButton
	local card = image(button, "ui_inv_card_empty", 0, 0, 0)
	card.Name = "Card"
	card.Size = UDim2.fromScale(1, 1)
	local icon = DesignKit.icon(button, 0, 0, 0)
	icon.AnchorPoint = Vector2.new(0.5, 0)
	icon.Position = UDim2.fromScale(0.5, 0.03)
	icon.Size = UDim2.fromScale(0.66, 0.6)
	local function line(lineName: string, y: number, color: Color3): TextLabel
		local label = make("TextLabel", {
			Name = lineName,
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Position = UDim2.fromScale(0.5, y),
			Size = UDim2.fromScale(0.92, 0.135),
			FontFace = DesignKit.HEAVY,
			TextColor3 = color,
			TextScaled = true,
			Text = "",
			ZIndex = 3,
		}, button) :: TextLabel
		kit.stroke(label, textSize)
		return label
	end
	local level = line("LevelLabel", 0.72, YELLOW)
	local nameLabel = line("NameLabel", 0.855, Color3.new(1, 1, 1))
	local check = image(button, "ui_inv_i_check", 0, 0, 0)
	check.AnchorPoint = Vector2.new(1, 0)
	check.Position = UDim2.fromScale(1.02, -0.01)
	check.Size = UDim2.fromScale(0.24, 0.21)
	check.ZIndex = 4
	check.Visible = false
	make("UICorner", { CornerRadius = UDim.new(0.1, 0) }, button)
	local selected = make("UIStroke", {
		Color = Color3.new(1, 1, 1),
		Thickness = 3,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Enabled = false,
	}, button) :: UIStroke
	return {
		Button = button,
		Image = card,
		Icon = icon,
		Level = level,
		Name = nameLabel,
		Check = check,
		Selected = selected,
	}
end

-- İkonu olmayan kartta yazılar ortaya gelir.
function EquipmentView.setIcon(card: Card, id: string?, empty: boolean?)
	local shown = id ~= nil and id ~= "" and id ~= "rbxassetid://0"
	card.Icon.Image = if shown then id :: string else ""
	card.Name.Position = UDim2.fromScale(0.5, if shown then 0.855 else 0.4)
	card.Name.Size = UDim2.fromScale(0.88, if shown then 0.135 elseif empty then 0.15 else 0.32)
	card.Name.TextWrapped = not shown
end

function EquipmentView.entry(view: View): Card
	return newCard("ItemEntry", view.List, 13)
end

function EquipmentView.layout(screen: ScreenGui, view: View): DesignKit.Layout?
	local result = kit.layout(screen)
	if result then
		local grid = view.List:FindFirstChildOfClass("UIGridLayout") :: UIGridLayout
		-- Telefonda 3, PC'de 4 sütun (liste 450 tasarım pikseli geniş).
		if result.IsPhone then
			grid.CellSize = UDim2.fromOffset(136, 151)
			grid.CellPadding = UDim2.fromOffset(12, 13)
			view.List.Position, view.List.Size = UDim2.fromOffset(22, 162), UDim2.fromOffset(462, 576)
		else
			grid.CellSize = UDim2.fromOffset(100, 111)
			grid.CellPadding = UDim2.fromOffset(11, 11)
			view.List.Position, view.List.Size = UDim2.fromOffset(22, 128), UDim2.fromOffset(462, 610)
		end
		-- Süzgeçler iki sıra (4 + 4); telefonda parmağa göre daha yüksek.
		for index, id in FILTERS do
			local filter = view.Filters[id]
			local w, h = 110, if result.IsPhone then 62 else 44
			local column, line = (index - 1) % 4, (index - 1) // 4
			filter.Frame.Position = UDim2.fromOffset(24 + column * (w + 3), 30 + line * (h + 3))
			filter.Frame.Size = UDim2.fromOffset(w, h)
			filter.Image.Size = UDim2.fromOffset(w, h)
			local label = filter.Frame:FindFirstChild("TitleLabel")
			if label and label:IsA("TextLabel") then
				label.Position = UDim2.fromOffset(w / 2, h / 2 - 2)
				label.Size = UDim2.fromOffset(w - 8, label.Size.Y.Offset)
			end
		end
	end
	return result
end

local function buildTop(root: Instance, view: any)
	local tabs = group(root, "TabsFrame", "Left", 464, 64, at(44, 84, 1), at(12, 6, 0.445))
	local function tab(name: string, index: number, card: string, iconKey: string, active: boolean)
		local item = frame(tabs, name, index * 238, 0, 226, 64)
		image(item, card, 0, 0, 226, 64)
		image(item, iconKey, 12, 1, 56).ImageTransparency = if active then 0 else 0.25
		local label = text(item, "TitleLabel", 143, 30, 24, {
			Width = 140,
			Color = if active then nil else LILAC,
			Ink = if active then Color3.fromRGB(63, 24, 2) else nil,
		})
		return hit(item, "Button"), label
	end
	local _, equipmentLabel = tab("EquipmentTab", 0, "ui_soul_tab_on_equip", "ui_i_bag", true)
	view.EquipmentLabel = equipmentLabel
	view.SoulTab, view.SoulLabel = tab("SoulTab", 1, "ui_soul_tab_idle", "ui_i_soul", false)

	local money = group(root, "CurrencyFrame", "Right", 464, 64, at(1406, 84, 1), at(590, 6, 0.445))
	image(money, "ui_soul_bar_money", 0, 0, 226, 64)
	image(money, "ui_soul_i_ticket", 10, 2, 60)
	view.TicketsLabel = text(money, "TicketsLabel", 143, 32, 24, {
		Width = 140,
		Color = Color3.fromRGB(205, 234, 255),
		Ink = ink.Rare,
	})
	image(money, "ui_soul_bar_money", 238, 0, 226, 64)
	image(money, "ui_i_gold", 252, 6, 52)
	view.GoldLabel = text(money, "GoldLabel", 381, 32, 24, { Width = 140, Color = YELLOW, Ink = ink.Legendary })
end

local function buildList(root: Instance, view: any)
	local holder = group(root, "ListPanel", "Left", 500, 800, at(40, 148, 1), at(9, 34, 0.435))
	image(holder, "ui_inv_list_panel", 0, 0, 500, 800)
	view.Filters = {}
	local function filter(id: string, index: number): Frame
		local item = frame(holder, `Filter_{id}`, 24 + index * 65, 30, 62, 46) -- asıl yeri: EquipmentView.layout
		view.Filters[id] =
			{ Frame = item, Image = image(item, "ui_inv_filter_off", 0, 0, 62, 46), Button = hit(item, "Button") }
		return item
	end
	view.FilterAllLabel = text(filter("All", 0), "TitleLabel", 31, 21, 16, { Width = 56, Color = LILAC, Phone = 28 })
	for index, slot in FILTERS do
		if slot == "All" then
			continue
		end
		local item = filter(slot, index)
		-- Yuva görseli yüklenene kadar düğmede yuvanın adı yazar.
		local key = `ui_inv_i_{string.lower(slot)}`
		if (SETTINGS.Images[key] or "") ~= "" then
			image(item, key, 14, 4, 34)
		else
			UiBuild.setText(
				text(item, "TitleLabel", 31, 21, 16, { Width = 56, Color = LILAC, Phone = 28 }),
				"Slot." .. slot
			)
		end
	end
	view.List = make("ScrollingFrame", {
		Name = "ListFrame",
		Position = UDim2.fromOffset(22, 128),
		Size = UDim2.fromOffset(462, 610),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 7,
		ScrollBarImageColor3 = YELLOW,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
	}, holder)
	make("UIGridLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, view.List)
	-- Seçili kartın kenarı kırpılmasın.
	make("UIPadding", {
		PaddingTop = UDim.new(0, 5),
		PaddingLeft = UDim.new(0, 5),
		PaddingBottom = UDim.new(0, 8),
	}, view.List)
	view.CountLabel = text(holder, "CountLabel", 250, 761, 18, { Color = LILAC, Phone = 22 })
end

local function buildSlots(root: Instance, view: any)
	view.Slots = {}
	for slot, place in SLOT_PLACES do
		local holder = group(root, `Slot_{slot}`, "Center", 138, 152, place[1], place[2])
		local card = newCard("Card", holder, 18)
		card.Button.AnchorPoint = Vector2.new(0.5, 0.5)
		card.Button.Position = UDim2.fromScale(0.5, 0.5)
		DesignKit.hover(card.Button)
		view.Slots[slot] = card
	end
end

local function buildBonus(root: Instance, view: any)
	local holder = group(root, "BonusPanel", "Center", 700, 172, at(650, 804, 1), at(250, 286, 0.546))
	image(holder, "ui_inv_bonus_panel", 0, 0, 700, 172)
	view.Bonus = holder
	view.BonusTitle = text(holder, "TotalTitleLabel", 350, 30, 19, { Color = YELLOW, Phone = 23 })
	view.BonusEmpty = text(holder, "EmptyLabel", 350, 96, 19, { Color = LILAC, Plain = true, Phone = 23 })
	view.BonusCells = {}
	-- 10 stat var: 5 sütun, 2 satır.
	for index = 1, 10 do
		local column, line = (index - 1) % 5, (index - 1) // 5
		local cell = frame(holder, `Cell_{index}`, 24 + column * 131, 48 + line * 54, 127, 48)
		image(cell, "ui_inv_bonus_cell", 0, 0, 127, 48)
		table.insert(view.BonusCells, {
			Frame = cell,
			Name = text(cell, "NameLabel", 63, 14, 13.5, { Width = 118, Color = LILAC, Plain = true, Phone = 18 }),
			Value = text(cell, "ValueLabel", 63, 33, 16, { Width = 118, Color = GREEN, Plain = true, Phone = 20 }),
		})
	end
end

local function buildDetail(root: Instance, view: any)
	local holder = group(root, "DetailFrame", "Right", 420, 800, at(1460, 148, 1), at(652, 34, 0.435))
	image(holder, "ui_inv_detail_panel", 0, 0, 420, 800)

	local content = frame(holder, "ContentFrame", 0, 0, 420, 800)
	view.DetailContent = content
	view.Hero = image(content, "ui_inv_hero_common", 24, 28, 372, 150)
	view.HeroIcon = DesignKit.icon(content, 138, 30, 144)
	view.Name = text(content, "NameLabel", 210, 209, 33, { Width = 368, Phone = 36 })
	view.Level = text(content, "LevelLabel", 210, 246, 18, { Width = 368, Color = YELLOW, Phone = 23 })
	-- Seviye çubuğu: her seviye bir kutu.
	local bar = make("Frame", {
		Name = "LevelBar",
		Position = UDim2.fromOffset(24, 268),
		Size = UDim2.fromOffset(372, 26),
		BackgroundColor3 = Color3.fromRGB(18, 10, 44),
	}, content) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 8) }, bar)
	view.LevelBar = bar
	view.LevelCells = {}
	local count = Config.Equipment.MaxLevel
	local step = (372 - 6) / count
	for index = 1, count do
		local cell = make("Frame", {
			Name = `Cell_{index}`,
			Position = UDim2.fromOffset(4 + (index - 1) * step, 4),
			Size = UDim2.fromOffset(step - 2, 18),
			BorderSizePixel = 0,
		}, bar) :: Frame
		make("UICorner", { CornerRadius = UDim.new(0, 5) }, cell)
		table.insert(view.LevelCells, cell)
	end
	view.NextLevel = text(content, "NextLevelLabel", 390, 309, 14, {
		Align = "Right",
		Width = 200,
		Color = GREEN,
		Plain = true,
		Phone = 19,
	})
	view.StatRows = {}
	local most = 1
	for _, amount in Config.Equipment.StatsPerRarity do
		most = math.max(most, amount)
	end
	for index = 1, most do
		local row = frame(content, `Stat_{index}`, 24, 324 + (index - 1) * 45, 372, 38)
		image(row, "ui_inv_stat_row", 0, 0, 372, 38)
		table.insert(view.StatRows, {
			Frame = row,
			Name = text(row, "NameLabel", 12, 19, 17, { Align = "Left", Width = 178, Plain = true, Phone = 22 }),
			Now = text(row, "NowLabel", 274, 19, 17, { Align = "Right", Width = 80, Plain = true, Phone = 22 }),
			Arrow = text(row, "ArrowLabel", 286, 18, 17, { Width = 14, Color = LILAC, Plain = true, Phone = 22 }),
			Next = text(row, "NextLabel", 362, 19, 17, {
				Align = "Right",
				Width = 66,
				Color = GREEN,
				Plain = true,
				Phone = 22,
			}),
		})
	end
	view.Description = text(content, "DescriptionLabel", 210, 380, 160, { Width = 350, Plain = true })
	view.Description.TextWrapped = true
	make("UITextSizeConstraint", { MaxTextSize = 24 }, view.Description)
	image(content, "ui_inv_divider", 60, 490, 300, 16)
	local function action(name: string, y: number, card: string, iconKey: string, dark: Color3): TextButton
		local object = kit.button(content, name, card, 24, y, 372, 60, 8)
		image(object, iconKey, 8, -1, 56)
		kit.mirror(object, text(object, "TitleLabel", 212, 27, 24, { Width = 230, Ink = dark, Phone = 28 }))
		return object
	end
	view.Upgrade = action("UpgradeButton", 528, "ui_inv_wide_green", "ui_inv_i_upgrade", ink.Uncommon)
	view.Equip = action("EquipButton", 606, "ui_inv_wide_blue", "ui_i_equip", ink.Rare)
	view.Sell = action("SellButton", 684, "ui_inv_wide_red", "ui_inv_i_sell", ink.Mythic)
	view.Empty = text(holder, "EmptyLabel", 210, 380, 22, { Width = 350, Color = LILAC, Phone = 27 })
end

local function buildClose(root: Instance, view: any)
	local close = group(root, "CloseFrame", "Center", 230, 60, at(885, 994, 1), nil)
	view.CloseButton = kit.button(close, "CloseButton", "ui_btn_exit", 0, 0, 230, 60)
	kit.mirror(view.CloseButton, text(view.CloseButton, "TitleLabel", 115, 28, 25, { Width = 190, Ink = ink.Mythic }))
	local small = group(root, "PhoneCloseFrame", "Right", 48, 48, nil, at(802, 1, 0.75))
	view.PhoneCloseButton = kit.button(small, "PhoneCloseButton", "ui_lobby_close", 0, 0, 48, 48, 6)
	image(view.PhoneCloseButton, "ui_lobby_icon_close", 11, 7, 26)
end

local function buildChest(root: Instance, view: any)
	local holder = group(root, "ChestGroup", "Center", 560, 400, at(680, 420, 1), at(272, 144, 0.54))
	image(DesignKit.panel(holder, 0, 0, 560, 400), "ui_i_bag", 40, 84, 130)
	view.ChestTitle = text(holder, "TitleLabel", 280, 50, 28, { Color = YELLOW, Width = 420, Phone = 32 })
	-- İki satıra kadar: kutu yüksek, yazı boyu sınırlı.
	view.ChestCount = text(holder, "ChestsLabel", 190, 118, 44, { Align = "Left", Width = 330, Plain = true })
	view.ChestResult = text(holder, "ResultLabel", 190, 184, 44, {
		Align = "Left",
		Width = 330,
		Color = GREEN,
		Plain = true,
	})
	for _, object in { view.ChestCount, view.ChestResult } do
		object.TextWrapped = true
		make("UITextSizeConstraint", { MaxTextSize = 22 }, object)
	end
	local function action(name: string, x: number, y: number, w: number, card: string, dark: Color3): TextButton
		local object = kit.button(holder, name, card, x, y, w, 58)
		kit.mirror(object, text(object, "TitleLabel", w / 2, 26, 21, { Width = w - 60, Ink = dark, Phone = 25 }))
		return object
	end
	view.OpenOne = action("OpenOneButton", 36, 232, 236, "ui_inv_wide_blue", ink.Rare)
	view.OpenAll = action("OpenAllButton", 288, 232, 236, "ui_inv_wide_green", ink.Uncommon)
	view.AutoSell = action("AutoSellButton", 96, 306, 368, "ui_lobby_btn_invitefriends", ink.Epic)
	view.ChestClose = kit.button(holder, "ChestCloseButton", "ui_lobby_close", 524, -12, 48, 48, 14)
	image(view.ChestClose, "ui_lobby_icon_close", 11, 7, 26)
end

function EquipmentView.build(screen: ScreenGui): View
	local function root(name: string): Frame
		return make("Frame", {
			Name = name,
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			Visible = false,
		}, screen)
	end
	local view: any = { Root = root("EquipmentFrame"), Chest = root("ChestFrame") }
	buildSlots(view.Root, view)
	buildBonus(view.Root, view)
	buildList(view.Root, view)
	buildDetail(view.Root, view)
	buildTop(view.Root, view)
	buildClose(view.Root, view)
	buildChest(view.Chest, view)
	return view :: View
end

return EquipmentView
