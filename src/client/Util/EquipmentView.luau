--!strict
-- Envanter ekranının Ekipman tarafını kurar. Mantık EquipmentController'da, yardımcılar Util/DesignKit. Soul tarafı
-- ayrı ekrandadır (Util/SoulScreenView); iki sekme aynı ekran gibi görünür. Sandık açma: Util/ChestView.
--   EquipmentFrame: solda süzgeçler ve item kartları, ortada karakter (Util/SoulStage), etrafında altıgen yuvalar,
--   altında toplam bonus, sağda seçili item.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local DesignKit = require(script.Parent.DesignKit)
local TabSlide = require(script.Parent.TabSlide)
local UiBuild = require(script.Parent.UiBuild)

local make = UiBuild.make
local frame, image = DesignKit.frame, DesignKit.image
local LILAC, GREEN = DesignKit.LILAC, Color3.fromRGB(125, 240, 154)
local WHITE = Color3.new(1, 1, 1)
local INNER = Color3.fromRGB(21, 13, 48)

-- Listedeki süzgeçler, soldan sağa.
local WEAPON = "Weapon"
local FILTERS = { "All", WEAPON, table.unpack(Config.Equipment.Slots) }
local CARD, GAP = 128, 16

-- Altıgen yuvaların yeri: x, y, genişlik (tasarım pikseli).
local SLOT_PLACES: { [string]: Vector3 } = {
	Head = Vector3.new(690, 190, 142),
	Body = Vector3.new(662, 356, 142),
	Hands = Vector3.new(690, 522, 142),
	Amulet = Vector3.new(1138, 190, 142),
	Ring = Vector3.new(1166, 356, 142),
	Feet = Vector3.new(1138, 522, 142),
	Weapon = Vector3.new(907, 694, 156),
}
local HEX_RATIO = 1.125

export type Card = {
	Button: TextButton,
	Edge: UIGradient, -- nadirlik kenarı
	Inner: UIGradient,
	Icon: ImageLabel,
	Name: TextLabel, -- ikonu henüz gelmemiş silahın adı (ikonun yerinde)
	Pill: Frame,
	PillFill: UIGradient,
	Level: TextLabel,
	Count: TextLabel?, -- sağ üstte adet ("x5"); sadece listedeki kartlarda
	Check: Frame,
	Selected: Frame,
}
export type StatRow = { Frame: Frame, Name: TextLabel, Now: TextLabel, Next: TextLabel, Arrow: TextLabel }
export type Filter = { Button: TextButton, Glyph: ImageLabel? }
export type BonusCell = { Frame: Frame, Name: TextLabel, Value: TextLabel }
export type Eye = { Button: TextButton, Image: ImageLabel }
export type View = {
	Screen: DesignKit.Screen,
	Root: Frame,
	Title: TextLabel,
	EquipmentLabel: TextLabel,
	SoulTab: TextButton,
	SoulLabel: TextLabel,
	GoldLabel: TextLabel,
	Filters: { [string]: Filter }, -- "All", "Weapon" ve yuvalar
	FilterAllLabel: TextLabel,
	List: ScrollingFrame,
	CountLabel: TextLabel,
	Stage: Frame, -- karakterin yeri
	Slots: { [string]: Card }, -- yuvalar ve "Weapon"
	Eyes: { [string]: Eye }, -- karakterde görünen yuvalar: göster / gizle
	DetailContent: Frame,
	Halo: ImageLabel,
	HeroIcon: ImageLabel,
	Name: TextLabel,
	Level: TextLabel,
	Description: TextLabel, -- silahın açıklaması (ekipmanda gizli)
	StatRows: { StatRow },
	Empty: TextLabel,
	Upgrade: TextButton,
	UpgradePrice: Frame,
	Equip: TextButton,
	EquipWide: TextButton, -- silahta tek kuşanma düğmesi (satış yok)
	Copies: TextLabel, -- yükseltmenin istediği kopya ("Kopya: 1 / 2")
	Sell: TextButton,
	BonusCells: { BonusCell },
	BonusEmpty: TextLabel,
	CloseButton: TextButton,
}

local EquipmentView = {}
EquipmentView.WEAPON = WEAPON

local kit = DesignKit.new(1.3)
local text = kit.text

local function gradient(parent: Instance, rotation: number?): UIGradient
	return make("UIGradient", { Rotation = rotation or 90 }, parent)
end

local function levelPill(parent: Instance, x: number, y: number): (Frame, UIGradient, TextLabel)
	local pill = frame(parent, "LevelPill", x - 33, y - 14, 66, 28)
	pill.BackgroundColor3 = WHITE
	pill.BackgroundTransparency = 0
	pill.ZIndex = 4
	make("UICorner", { CornerRadius = UDim.new(0, 13) }, pill)
	local fill = gradient(pill)
	return pill, fill, text(pill, "LevelLabel", 33, 14, 17, { Width = 60, Clean = true, Phone = 22 })
end

local function selectFrame(parent: Instance, x: number, y: number, w: number, h: number): Frame
	local object = frame(parent, "SelectFrame", x, y, w, h)
	object.Visible = false
	kit.border(object, WHITE, 5, 30)
	return object
end

-- Listedeki kare kart.
local function squareCard(name: string, parent: Instance): Card
	local button = make("TextButton", {
		Name = name,
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(CARD, CARD),
		Text = "",
	}, parent) :: TextButton
	local shadow = frame(button, "ShadowFrame", 0, 7, CARD, CARD)
	shadow.BackgroundColor3 = Color3.fromRGB(8, 4, 22)
	shadow.BackgroundTransparency = 0.55
	make("UICorner", { CornerRadius = UDim.new(0, 24) }, shadow)
	local edge = frame(button, "EdgeFrame", 0, 0, CARD, CARD)
	edge.BackgroundColor3 = WHITE
	edge.BackgroundTransparency = 0
	make("UICorner", { CornerRadius = UDim.new(0, 24) }, edge)
	local inner = frame(button, "InnerFrame", 6, 6, CARD - 12, CARD - 12)
	inner.BackgroundColor3 = WHITE
	inner.BackgroundTransparency = 0
	make("UICorner", { CornerRadius = UDim.new(0, 19) }, inner)
	local icon = DesignKit.icon(button, 16, 14, 96)
	local nameLabel =
		text(button, "NameLabel", CARD / 2, 62, 18, { Width = CARD - 14, Lines = 3, Phone = 22, Tight = true })
	local pill, fill, level = levelPill(button, CARD / 2, CARD - 3)
	local check = frame(button, "CheckFrame", -8, -8, 38, 38)
	check.BackgroundColor3 = DesignKit.ACTIVE
	check.BackgroundTransparency = 0
	check.ZIndex = 5
	check.Visible = false
	kit.border(check, INNER, 4, 19)
	local sword = image(check, "ui_inv_i_weapon", 9, 9, 20)
	sword.ImageColor3 = Color3.fromRGB(58, 28, 0)
	sword.BackgroundTransparency = 1
	local count =
		text(button, "CountLabel", CARD - 12, 20, 21, { Align = "Right", Width = 76, Clean = true, Phone = 26 })
	count.ZIndex = 4
	return {
		Button = button,
		Edge = gradient(edge),
		Inner = gradient(inner),
		Icon = icon,
		Name = nameLabel,
		Pill = pill,
		PillFill = fill,
		Level = level,
		Count = count,
		Check = check,
		Selected = selectFrame(button, -4, -4, CARD + 8, CARD + 8),
	}
end

-- Karakterin etrafındaki altıgen yuva.
local function hexCard(name: string, parent: Instance, place: Vector3): Card
	local w, h = place.Z, place.Z * HEX_RATIO
	local button = make("TextButton", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(place.X + w / 2, place.Y + h / 2),
		Size = UDim2.fromOffset(w, h),
		Text = "",
		ZIndex = 3,
	}, parent) :: TextButton
	local function hex(hexName: string, inset: number, y: number): ImageLabel
		local item = image(button, "ui_hex", inset, inset * HEX_RATIO + y, w - inset * 2, (w - inset * 2) * HEX_RATIO)
		item.Name = hexName
		item.BackgroundTransparency = 1
		return item
	end
	local shadow = hex("ShadowImage", 0, 8)
	shadow.ImageColor3 = Color3.fromRGB(8, 4, 22)
	shadow.ImageTransparency = 0.5
	local selected = hex("SelectFrame", -7, 0)
	selected.Visible = false
	local edge, inner = hex("EdgeImage", 0, 0), hex("InnerImage", 7, 0)
	local icon = DesignKit.icon(button, w * 0.19, h * 0.19, w * 0.62)
	local nameLabel =
		text(button, "NameLabel", w / 2, h / 2, 18, { Width = w - 36, Lines = 3, Phone = 22, Tight = true })
	local pill, fill, level = levelPill(button, w / 2, h - 18)
	local check = frame(button, "CheckFrame", 0, 0, 0, 0)
	check.Visible = false
	DesignKit.hover(button)
	return {
		Button = button,
		Edge = gradient(edge),
		Inner = gradient(inner),
		Icon = icon,
		Name = nameLabel,
		Pill = pill,
		PillFill = fill,
		Level = level,
		Check = check,
		Selected = selected :: any,
	}
end

-- Kartın adedi (kendisi dahil); 1 ise yazmaz.
function EquipmentView.setCount(card: Card, count: number)
	if card.Count then
		card.Count.Text = if count > 1 then `x{count}` else ""
	end
end

-- Kartı doldurur. rarity nil: boş yuva; glyph: ikonu olmayan yuvanın soluk simgesi. level "" ise etiket gizlenir.
-- name verilirse ikon yokken simge yerine ad yazılır (ikonu gelmemiş silahlar birbirinden ayrılsın).
function EquipmentView.setCard(card: Card, rarity: string?, icon: string?, level: string, glyph: string?, name: string?)
	local tone = if rarity then DesignKit.RARITY_EDGE[rarity] else nil
	card.Edge.Color = if tone
		then ColorSequence.new(tone.Top, tone.Bottom)
		else ColorSequence.new(Color3.fromRGB(104, 90, 160), Color3.fromRGB(74, 62, 122))
	card.Inner.Color = if tone
		then ColorSequence.new(tone.Ink:Lerp(tone.Bottom, 0.3), tone.Ink)
		else ColorSequence.new(INNER)
	local shown = icon ~= nil and icon ~= "" and icon ~= "rbxassetid://0"
	if shown then
		card.Icon.Image = icon :: string
	else
		DesignKit.setImage(card.Icon, glyph or "ui_fx_none")
		card.Icon.BackgroundTransparency = 1
	end
	card.Icon.ImageColor3 = if shown then WHITE else Color3.fromRGB(122, 104, 196)
	card.Icon.ImageTransparency = if shown then 0 else 0.35
	card.Name.Text = if shown then "" else name or ""
	card.Icon.Visible = shown or name == nil
	card.Pill.Visible = level ~= ""
	card.Level.Text = level
	if tone then
		card.PillFill.Color = ColorSequence.new(tone.Top:Lerp(tone.Bottom, 0.35), tone.Bottom)
	end
end

function EquipmentView.entry(view: View): Card
	return squareCard("ItemEntry", view.List)
end

function EquipmentView.layout(screen: ScreenGui): DesignKit.Layout?
	return kit.layout(screen)
end

function EquipmentView.setFilter(filter: Filter, active: boolean)
	filter.Button.BackgroundColor3 = if active then DesignKit.ACTIVE else Color3.new()
	filter.Button.BackgroundTransparency = if active then 0 else 0.65
	local label = filter.Button:FindFirstChild("TitleLabel")
	local ink = if active then Color3.fromRGB(58, 28, 0) else Color3.fromRGB(217, 208, 255)
	if filter.Glyph then
		filter.Glyph.ImageColor3 = ink
	elseif label and label:IsA("TextLabel") then
		label.TextColor3 = ink
	end
end

-- Toplam bonus kutuları: 6'ya kadar 3, 8'e kadar 4, fazlası 5 sütun.
function EquipmentView.setBonus(view: View, rows: { { Name: string, Value: string } })
	local columns = if #rows > 8 then 5 elseif #rows > 6 then 4 else 3
	local width = (542 - (columns - 1) * 9) / columns
	view.BonusEmpty.Visible = #rows == 0
	for index, cell in view.BonusCells do
		local row = rows[index]
		cell.Frame.Visible = row ~= nil
		if row then
			local column, line = (index - 1) % columns, (index - 1) // columns
			cell.Frame.Position = UDim2.fromOffset(714 + column * (width + 9), 896 + line * 73)
			cell.Frame.Size = UDim2.fromOffset(width, 64)
			for _, label in { cell.Name, cell.Value } do
				label.Position = UDim2.fromOffset(width / 2, label.Position.Y.Offset)
				label.Size = UDim2.new(UDim.new(0, width - 12), label.Size.Y)
			end
			cell.Name.Text = row.Name
			cell.Value.Text = row.Value
		end
	end
end

local function buildList(panel: Instance, view: any)
	view.Filters = {}
	for index, id in FILTERS do
		local button = make("TextButton", {
			Name = `Filter_{id}`,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(121.5 + (index - 1) * 71, 196),
			Size = UDim2.fromOffset(63, 56),
			Text = "",
		}, panel) :: TextButton
		make("UICorner", { CornerRadius = UDim.new(0, 16) }, button)
		DesignKit.hover(button)
		local glyph: ImageLabel? = nil
		if id == "All" then
			view.FilterAllLabel = text(button, "TitleLabel", 31.5, 28, 17, { Width = 58, Clean = true, Phone = 20 })
		else
			glyph = image(button, "ui_inv_i_" .. string.lower(id), 15, 12, 32)
			glyph.BackgroundTransparency = 1
		end
		view.Filters[id] = { Button = button, Glyph = glyph }
	end
	view.List = make("ScrollingFrame", {
		Name = "ListFrame",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(76, 238),
		Size = UDim2.fromOffset(600, 768),
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = DesignKit.ACTIVE,
		ScrollBarImageTransparency = 0.3,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
	}, panel)
	make("UIGridLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		CellSize = UDim2.fromOffset(CARD, CARD),
		CellPadding = UDim2.fromOffset(GAP, GAP),
		FillDirectionMaxCells = 4,
	}, view.List)
	-- Seçili kartın kenarı ve kuşanma işareti kırpılmasın.
	make("UIPadding", {
		PaddingTop = UDim.new(0, 14),
		PaddingLeft = UDim.new(0, 14),
		PaddingBottom = UDim.new(0, 24),
	}, view.List)
	view.CountLabel = text(panel, "CountLabel", 90, 1026, 19, { Align = "Left", Color = LILAC, Plain = true })
end

local function buildCharacter(panel: Instance, view: any)
	view.Slots, view.Eyes = {}, {}
	for slot, place in SLOT_PLACES do
		view.Slots[slot] = hexCard(`Slot_{slot}`, panel, place)
	end
	for _, slot in Config.Equipment.VisibleSlots do
		local place = SLOT_PLACES[slot]
		local button = make("TextButton", {
			Name = `Eye_{slot}`,
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Color3.fromRGB(122, 118, 144),
			Position = UDim2.fromOffset(place.X + 130, place.Y + 30),
			Size = UDim2.fromOffset(34, 34),
			Text = "",
			ZIndex = 5,
		}, panel) :: TextButton
		kit.border(button, INNER, 4, 17)
		DesignKit.hover(button)
		local eye = image(button, "ui_g_eye", 7, 7, 20)
		eye.BackgroundTransparency = 1
		view.Eyes[slot] = { Button = button, Image = eye }
	end
	view.BonusEmpty = text(panel, "EmptyLabel", 985, 960, 19, { Width = 520, Color = LILAC, Plain = true })
	view.BonusCells = {}
	for index = 1, 10 do
		local cell = kit.slate(panel, `Cell_{index}`, 714, 896, 174, 64, 16)
		table.insert(view.BonusCells, {
			Frame = cell,
			Name = text(cell, "NameLabel", 87, 20, 15, { Width = 160, Color = LILAC, Plain = true }),
			Value = text(cell, "ValueLabel", 87, 44, 21, { Width = 160, Clean = true }),
		})
	end
end

local function buildDetail(panel: Instance, view: any)
	local content = frame(panel, "ContentFrame", 1340, 150, 490, 870)
	view.DetailContent = content
	view.Halo = image(content, "ui_fx_glow", 5, -90, 480)
	view.Halo.ImageTransparency = 0.35
	view.HeroIcon = DesignKit.icon(content, 125, 20, 240)
	view.HeroIcon.ZIndex = 2
	view.Name = text(content, "NameLabel", 245, 303, 46, { Width = 490, Clean = true })
	view.Level = text(content, "LevelLabel", 245, 349, 21, { Width = 490, Clean = true })
	view.StatRows = {}
	local most = 1
	for _, amount in Config.Equipment.StatsPerRarity do
		most = math.max(most, amount)
	end
	for index = 1, most do
		local row = kit.slate(content, `Stat_{index}`, 0, 384 + (index - 1) * 64, 490, 54, 16)
		table.insert(view.StatRows, {
			Frame = row,
			Name = text(row, "NameLabel", 20, 27, 22, { Align = "Left", Width = 240, Plain = true }),
			Now = text(row, "NowLabel", 366, 27, 22, { Align = "Right", Width = 104, Clean = true }),
			Arrow = text(row, "ArrowLabel", 380, 26, 22, { Width = 14, Color = DesignKit.DIM, Plain = true }),
			Next = text(row, "NextLabel", 472, 27, 22, { Align = "Right", Width = 80, Color = GREEN, Clean = true }),
		})
	end
	view.Description = text(content, "DescriptionLabel", 245, 522, 21, { Width = 470, Plain = true, Lines = 5 })
	view.Copies = text(content, "CopiesLabel", 245, 626, 22, { Width = 480, Clean = true })
	view.Upgrade = kit.soft(content, "UpgradeButton", "Green", 0, 658, 490, 86, 29, { Icon = "ui_g_up", Price = true })
	view.UpgradePrice = view.Upgrade:FindFirstChild("PriceFrame")
	view.Equip = kit.soft(content, "EquipButton", "Blue", 0, 754, 238, 86, 27, { Icon = "ui_inv_i_weapon" })
	view.Sell = kit.soft(content, "SellButton", "Red", 252, 754, 238, 86, 27, { Icon = "ui_g_bag", Price = true })
	view.EquipWide = kit.soft(content, "EquipWideButton", "Blue", 0, 754, 490, 86, 29, { Icon = "ui_inv_i_weapon" })
	view.Empty = text(panel, "EmptyLabel", 1585, 460, 22, { Width = 450, Color = LILAC, Plain = true })
end

function EquipmentView.build(screen: ScreenGui): View
	local window = kit.screen(screen, "EquipmentFrame")
	local view: any = { Screen = window, Root = window.Root, Title = window.Title, CloseButton = window.Close }
	local _, equipmentLabel = kit.tab(window, "EquipmentTab", true)
	view.EquipmentLabel = equipmentLabel
	view.SoulTab, view.SoulLabel = kit.tab(window, "SoulTab", false)
	view.GoldLabel = kit.coin(window, "Gold", "ui_i_gold")
	view.Stage = frame(window.Panel, "StageFrame", 773, 176, 424, 536)
	local layers = TabSlide.layers(window.Panel)
	buildList(layers.Left, view)
	buildCharacter(layers.Middle, view)
	buildDetail(layers.Right, view)
	return view :: View
end

return EquipmentView
