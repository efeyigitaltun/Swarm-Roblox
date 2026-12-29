--!strict
-- Pasif Ağaç ekranının parçalarını kurar. Mantık PassiveTreeController'da.
--   MapFrame: sürüklenen ve yakınlaşan petek. Her kademe ayrı bir altıgen; altıgenler bitişik, çizgi yok.
--   DetailFrame: haritanın üstünde, sağda duran kart; seçili kademe. Boyu içeriği kadardır.
--   ArmsFrame: ortaya dön ve dört kolun sayaçları (basınca oraya gider). Yakınlaştırma tekerlek ya da iki parmakla.
--   SlotsFrame: başlığın yanında silah ve Soul yuvaları; açık yuva renkli, kapalı yuva kilitli altıgen (basınca dalına gider).
-- Konum yarım adım cinsindendir (Config/init): komşu altıgen aynı satırda ±2, üst/alt satırda ±1 sütun.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local CardImages = require(ReplicatedStorage.Shared.Config.CardImages)
local DesignKit = require(script.Parent.DesignKit)
local UiBuild = require(script.Parent.UiBuild)

local make = UiBuild.make
local frame, image = DesignKit.frame, DesignKit.image
local WHITE, INK, LILAC = Color3.new(1, 1, 1), DesignKit.INK, DesignKit.LILAC

local STEP_X = 66 -- yarım sütun
local STEP_Y = 114 -- satır arası
local HEX_W, HEX_H, HEX_SHIFT = 150, 164, 4 -- görselin gölgesi altta: ortası 4 piksel aşağıda
local HIT_W, HIT_H = 124, 112 -- dokunma alanı: komşu satırla çakışmaz
local SELECTED_Z = 2
local STROKE = 0.14 -- yazı kenarı / yazı boyu
local FOCUS = Vector2.new(705, 545) -- haritanın görünen ortası (sağda kart durur)
local CARD_X, CARD_Y, CARD_W, CARD_PAD = 1430, 150, 400, 14
local INNER_W = CARD_W - CARD_PAD * 2 -- kartın içi
local HEAD_H = 184 -- ikonun durduğu renkli kutu
local PIP_W, PIP_H, PIP_STEP = 52, 57, 53 -- başlıktaki yuva altıgeni
local CENTER_COLOR = Color3.fromRGB(190, 140, 255)
local ROW_H, UNLOCK_H, NEXT_H, EMPTY_H = 46, 74, 96, 124
local MAX_NEXT = 3 -- "Açınca sırada" en fazla kaç kademe gösterir

export type Look = { Suffix: string, Color: string, Tone: DesignKit.CardColors }
local function look(suffix: string, top: number, bottom: number, dark: number): Look
	return {
		Suffix = suffix,
		Color = suffix,
		Tone = {
			Top = Color3.fromHex(string.format("%06x", top)),
			Bottom = Color3.fromHex(string.format("%06x", bottom)),
			Ink = Color3.fromHex(string.format("%06x", dark)),
		},
	}
end
local LOOKS: { [string]: Look } = {
	Red = look("r", 0xff8a80, 0xd32a48, 0x4f0a20),
	Green = look("g", 0x8df08a, 0x1f9a48, 0x083f22),
	Blue = look("b", 0x7fd0ff, 0x2270e6, 0x0a2c70),
	Yellow = look("y", 0xffe072, 0xee9216, 0x6b3300),
}
-- Dört ana kolun rengi; yan dallar çıktıkları kolun rengini alır.
local ARM_COLORS: { [string]: string } = { max_health = "Green", damage = "Red", move_speed = "Blue", luck = "Yellow" }
local ARMS = { "damage", "max_health", "move_speed", "luck" }
-- Dal ikonu: pasif kart ikonu ya da Config/UiImages anahtarı. Listede olmayan dal ağaç ikonunu gösterir.
local PASSIVE_ICONS: { [string]: string } = {
	max_health = "passive_max_hp",
	damage = "passive_damage",
	move_speed = "passive_move_speed",
	luck = "passive_luck",
	dodge = "passive_dodge",
	regen = "passive_regen",
	armor = "passive_armor",
	life_steal = "passive_life_steal",
	thorns = "passive_damage_reflect",
	crit_chance = "passive_crit_chance",
	attack_speed = "passive_attack_speed",
	crit_damage = "passive_crit_damage",
	boss_damage = "passive_boss_damage",
	multishot = "passive_projectile_count",
	area = "passive_area",
	bounce = "passive_bounce",
	pickup_range = "passive_pickup_range",
	xp_gain = "passive_xp_gain",
	gold_gain = "passive_gold_gain",
}
local UI_ICONS: { [string]: string } = {
	soul_slot = "ui_i_soul",
	card_reroll = "ui_tree_i_reroll",
	card_banish = "ui_tree_i_banish",
	bonus_chest = "ui_i_bag",
	offline_gold = "ui_i_gold",
	friend_bonus = "ui_lobby_icon_friends",
	daily_gold = "ui_lobby_icon_daily",
}

export type Node = {
	Button: TextButton,
	Hex: ImageLabel,
	Icon: ImageLabel,
	Name: TextLabel,
	Teaser: TextLabel,
	Price: Frame,
	Cost: TextLabel,
	Look: Look,
}
export type Next = { Button: TextButton, Icon: ImageLabel, Name: TextLabel }
export type Pip = { Hex: ImageLabel, Glyph: ImageLabel, Lock: ImageLabel }
export type Slots = { Button: TextButton, Label: TextLabel, Pips: { Pip }, Hex: string }
export type Arm = { Button: TextButton, Name: TextLabel, Count: TextLabel }
export type View = {
	Root: Frame,
	Map: Frame,
	Canvas: Frame,
	CanvasScale: UIScale,
	Select: ImageLabel,
	CenterLabel: TextLabel,
	Title: TextLabel,
	GoldLabel: TextLabel,
	WeaponSlots: Slots,
	SoulSlots: Slots,
	Arms: { [string]: Arm },
	Card: Frame,
	CardEdge: UIStroke,
	Content: Frame,
	Head: DesignKit.Tile,
	Disc: ImageLabel,
	HeroIcon: ImageLabel,
	Name: TextLabel,
	LevelBar: Frame,
	LevelCells: { Frame },
	NowRow: Frame,
	NowTitle: TextLabel,
	NowValue: TextLabel,
	TotalRow: Frame,
	TotalTitle: TextLabel,
	TotalValue: TextLabel,
	NextTitle: TextLabel,
	Next: { Next },
	Unlock: TextButton,
	UnlockIcon: ImageLabel,
	UnlockCost: TextLabel,
	Description: TextLabel,
	Empty: TextLabel,
	Center: TextButton,
	CenterName: TextLabel,
	CloseButton: TextButton,
}

local TreeView = {}
TreeView.ARMS = ARMS
TreeView.PHONE_SCALE = DesignKit.PHONE_SCREEN
TreeView.FOCUS = FOCUS

local kit = DesignKit.new(1.18)
local text = kit.text

-- Haritadaki yazılar yakınlaştıkça büyür; UIStroke büyümediği için kalınlığı burada izlenir.
local mapStrokes: { { Stroke: UIStroke, Size: number } } = {}
local mapScale = 1

-- Haritadaki yazı: ortası (x, y); satırlar kutuya sığacak kadar küçülür.
local function mapText(
	parent: Instance,
	name: string,
	x: number,
	y: number,
	w: number,
	size: number,
	lines: number,
	dark: Color3
): TextLabel
	local label = make("TextLabel", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, size * 1.12 * lines),
		FontFace = DesignKit.HEAVY,
		TextColor3 = WHITE,
		TextScaled = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Text = "",
		ZIndex = 3,
	}, parent) :: TextLabel
	make("UITextSizeConstraint", { MaxTextSize = size }, label)
	local stroke = make("UIStroke", {
		Color = dark,
		LineJoinMode = Enum.LineJoinMode.Round,
		Thickness = math.max(size * STROKE * mapScale, 0.6),
	}, label) :: UIStroke
	table.insert(mapStrokes, { Stroke = stroke, Size = size })
	return label
end

function TreeView.setMapScale(scale: number)
	if math.abs(scale - mapScale) < 0.001 then
		return
	end
	mapScale = scale
	for _, item in mapStrokes do
		item.Stroke.Thickness = math.max(item.Size * STROKE * scale, 0.6)
	end
end

-- Hücrenin tuvaldeki yeri (ortadaki altıgen 0,0).
function TreeView.cell(column: number, row: number): Vector2
	return Vector2.new(column * STEP_X, row * STEP_Y)
end

function TreeView.look(branchKey: string): Look
	local key = branchKey
	for _ = 1, #Config.PassiveTree.Branches do
		if ARM_COLORS[key] then
			return LOOKS[ARM_COLORS[key]]
		end
		local from: string? = nil
		for _, branch in Config.PassiveTree.Branches do
			if branch.Key == key then
				from = branch.From
			end
		end
		if from == nil then
			break
		end
		key = from
	end
	return LOOKS.Red
end

function TreeView.setIcon(target: ImageLabel, branch: string)
	local passive = PASSIVE_ICONS[branch]
	if branch == "weapon_slot" then
		target.Image = CardImages.WeaponIcons.weapon_katana
	elseif passive then
		target.Image = CardImages.PassiveIcons[passive] or ""
	else
		DesignKit.setImage(target, UI_ICONS[branch] or "ui_lobby_icon_tree")
		target.BackgroundTransparency = 1
	end
end

local function hexImage(parent: Instance, key: string): ImageLabel
	local object = image(parent, key, (HIT_W - HEX_W) / 2, (HIT_H - HEX_H) / 2 + HEX_SHIFT, HEX_W, HEX_H)
	object.Name = "Hex"
	return object
end

local function placeIcon(icon: ImageLabel, top: number, size: number)
	icon.Position = UDim2.fromOffset((HIT_W - size) / 2, HIT_H / 2 + top)
	icon.Size = UDim2.fromOffset(size, size)
end

function TreeView.node(view: View, name: string, branch: string, position: Vector2): Node
	local shade = TreeView.look(branch)
	local button = make("TextButton", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(position.X, position.Y),
		Size = UDim2.fromOffset(HIT_W, HIT_H),
		Text = "",
		Visible = false,
	}, view.Canvas) :: TextButton
	local hex = hexImage(button, `ui_node_{shade.Suffix}_open`)
	local icon = DesignKit.icon(button, 0, 0, 86)
	icon.ZIndex = 2
	TreeView.setIcon(icon, branch)
	local price = frame(button, "PriceFrame", HIT_W / 2 - 50, HIT_H / 2 + 44, 100, 32)
	price.BackgroundColor3 = WHITE
	price.BackgroundTransparency = 0
	price.ZIndex = 4
	make("UICorner", { CornerRadius = UDim.new(0, 11) }, price)
	make("UIGradient", { Rotation = 90 }, price)
	local edge = make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Thickness = 3 }, price) :: UIStroke
	table.insert(mapStrokes, { Stroke = edge, Size = 3 / STROKE })
	image(price, "ui_i_gold", 8, 5, 22).BackgroundTransparency = 1
	return {
		Button = button,
		Hex = hex,
		Icon = icon,
		Name = mapText(button, "NameLabel", HIT_W / 2, HIT_H / 2 + 19, 118, 15.5, 2, shade.Tone.Ink),
		Teaser = mapText(button, "TeaserLabel", HIT_W / 2, HIT_H / 2 - 30, 60, 50, 1, INK),
		Price = price,
		Cost = mapText(price, "CostLabel", 62, 6, 66, 17, 1, INK),
		Look = shade,
	}
end

local PRICE_ON = ColorSequence.new(Color3.fromRGB(130, 248, 88), Color3.fromRGB(70, 208, 50))
local PRICE_OFF = ColorSequence.new(Color3.fromRGB(124, 134, 166), Color3.fromRGB(92, 100, 128))

-- Altıgeni durumuna göre boyar: "Owned", "Available", "Teaser".
function TreeView.paint(node: Node, state: string, isPhone: boolean, affordable: boolean)
	local owned, teaser = state == "Owned", state == "Teaser"
	DesignKit.setImage(
		node.Hex,
		if teaser then "ui_node_hidden" else `ui_node_{node.Look.Suffix}_{if owned then "open" else "next"}`
	)
	node.Hex.ImageColor3 = if teaser then node.Look.Tone.Top else WHITE
	node.Icon.Visible = not teaser
	node.Name.Visible = not teaser
	node.Teaser.Visible = teaser
	node.Price.Visible = state == "Available"
	-- Fiyat etiketi alttaki komşunun üstüne taşar: açılabilir düğümler önde, aralarında üst sıradaki öndedir.
	local row = math.floor(node.Button.Position.Y.Offset / HIT_H)
	node.Button.ZIndex = if state == "Available" then math.clamp(500 - row, 3, 1000) else 1
	if teaser then
		node.Teaser.Text = "?"
		node.Teaser.TextColor3 = node.Look.Tone.Top
		return
	end
	placeIcon(node.Icon, if owned then -66 else -62, if owned then 86 else 72)
	node.Name.Position = UDim2.fromOffset(HIT_W / 2, HIT_H / 2 + (if owned then 19 else 8))
	-- Telefonda sadece kademe numarası: ad sağdaki panelde yazar.
	local limit = node.Name:FindFirstChildOfClass("UITextSizeConstraint")
	if limit then
		limit.MaxTextSize = if isPhone then 28 else 15.5
	end
	local gradient = node.Price:FindFirstChildOfClass("UIGradient")
	local edge = node.Price:FindFirstChildOfClass("UIStroke")
	if gradient and edge then
		gradient.Color = if affordable then PRICE_ON else PRICE_OFF
		edge.Color = if affordable then Color3.fromRGB(12, 74, 23) else Color3.fromRGB(32, 38, 74)
	end
end

-- Seçim halkası düğümün içinde durur: altıgenin üstünde, fiyat etiketinin altında.
function TreeView.select(view: View, node: Node?)
	local before = view.Select.Parent
	if before and before:IsA("TextButton") and before.ZIndex == SELECTED_Z then
		before.ZIndex = 1
	end
	view.Select.Visible = node ~= nil
	view.Select.Parent = if node then node.Button else view.Canvas
	if node and node.Button.ZIndex == 1 then
		node.Button.ZIndex = SELECTED_Z -- açılmış komşular halkayı örtmesin
	end
end

-- Kenarlara doğru koyulaşan perde: harita başlığın ve alttaki düğmelerin arkasında kaybolur.
local function shade(parent: Instance, name: string, position: UDim2, size: UDim2, rotation: number, solid: number)
	local object = make("Frame", {
		Name = name,
		BackgroundColor3 = DesignKit.BACKDROP,
		BorderSizePixel = 0,
		Position = position,
		Size = size,
		ZIndex = 2,
	}, parent) :: Frame
	make("UIGradient", {
		Rotation = rotation,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.03),
			NumberSequenceKeypoint.new(solid, 0.08),
			NumberSequenceKeypoint.new(1, 1),
		}),
	}, object)
	return object
end

local function buildMap(panel: Instance, view: any)
	local map = frame(panel, "MapFrame", 0, 0, 1920, 1080)
	local canvas = frame(map, "NodesFrame", 0, 0, 0, 0)
	view.Map, view.Canvas = map, canvas
	view.CanvasScale = make("UIScale", {}, canvas)

	local center = frame(canvas, "CenterNode", -HIT_W / 2, -HIT_H / 2, HIT_W, HIT_H)
	hexImage(center, "ui_node_center")
	local icon = DesignKit.icon(center, 0, 0, 86)
	icon.ZIndex = 2
	placeIcon(icon, -66, 86)
	DesignKit.setImage(icon, "ui_lobby_icon_tree")
	icon.BackgroundTransparency = 1
	view.CenterLabel =
		mapText(center, "TitleLabel", HIT_W / 2, HIT_H / 2 + 19, 118, 15.5, 2, Color3.fromRGB(44, 11, 108))

	local select = image(canvas, "ui_node_select", HIT_W / 2, HIT_H / 2 + HEX_SHIFT, HEX_W, HEX_H)
	select.AnchorPoint = Vector2.new(0.5, 0.5)
	select.BackgroundTransparency = 1
	select.ZIndex = 3
	select.Visible = false
	view.Select = select

	shade(panel, "TopShade", UDim2.fromOffset(-2000, -400), UDim2.fromOffset(6000, 590), 90, 0.86)
	shade(panel, "BottomShade", UDim2.fromOffset(-2000, 900), UDim2.fromOffset(6000, 600), -90, 0.88)
end

-- Yuva sırası: üstte adı ve sayısı, altında yuva başına bir altıgen. hex: açık yuvanın görseli.
local function slotRow(parent: Instance, name: string, order: number, hex: string, glyph: string, most: number): Slots
	local width = most * PIP_STEP
	local button = make("TextButton", {
		Name = name,
		BackgroundTransparency = 1,
		LayoutOrder = order,
		Size = UDim2.fromOffset(width, 88),
		Text = "",
	}, parent) :: TextButton
	local pips: { Pip } = {}
	for index = 1, most do
		local object = image(button, hex, (index - 1) * PIP_STEP, 30, PIP_W, PIP_H)
		object.Name = `Slot_{index}`
		local size = if glyph == "ui_i_soul" then 38 else 29
		local filled = image(object, glyph, (PIP_W - size) / 2, 26 - size / 2, size)
		filled.BackgroundTransparency = 1
		local lock = image(object, "ui_g_lock", (PIP_W - 21) / 2, 16, 21)
		lock.BackgroundTransparency = 1
		lock.ImageTransparency = 0.45
		pips[index] = { Hex = object, Glyph = filled, Lock = lock }
	end
	return {
		Button = button,
		Label = text(button, "CountLabel", 1, 11, 18, { Align = "Left", Width = width, Clean = true }),
		Pips = pips,
		Hex = hex,
	}
end

-- Açık yuvalar renkli, kalanlar kilitli.
function TreeView.setSlots(slots: Slots, count: number)
	for index, pip in slots.Pips do
		local open = index <= count
		DesignKit.setImage(pip.Hex, if open then slots.Hex else "ui_node_hidden")
		pip.Glyph.Visible = open
		pip.Lock.Visible = not open
	end
end

local function buildControls(panel: Instance, header: Frame, view: any)
	local slots = frame(header, "SlotsFrame", 0, 0, 0, 88)
	slots.AutomaticSize = Enum.AutomaticSize.X
	slots.LayoutOrder = 2
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 36),
	}, slots)
	view.WeaponSlots =
		slotRow(slots, "WeaponSlotsFrame", 1, "ui_node_r_open", "ui_inv_i_weapon", Config.Progression.MaxWeapons)
	view.SoulSlots = slotRow(slots, "SoulSlotsFrame", 2, "ui_node_center", "ui_i_soul", Config.PassiveTree.MaxSoulSlots)

	local arms = frame(panel, "ArmsFrame", 90, 968, 940, 58)
	arms.ZIndex = 5
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 14),
	}, arms)
	local function pill(name: string, order: number, color: Color3): (TextButton, ImageLabel, TextLabel)
		local button = make("TextButton", {
			Name = name,
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundColor3 = DesignKit.SLATE,
			BackgroundTransparency = 0.12,
			LayoutOrder = order,
			Size = UDim2.fromOffset(0, 58),
			Text = "",
		}, arms) :: TextButton
		kit.border(button, color, 4, 17)
		make("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 18) }, button)
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 9),
		}, button)
		local icon = DesignKit.icon(button, 0, 0, 40)
		local label = text(button, "NameLabel", 0, 0, 19, { Flow = true, Clean = true })
		label.LayoutOrder = 2
		return button, icon, label
	end
	-- Haritayı ortaya ve ilk yakınlığa döndürür.
	local center, centerIcon, centerName = pill("CenterButton", 0, CENTER_COLOR)
	DesignKit.setImage(centerIcon, "ui_lobby_icon_tree")
	centerIcon.BackgroundTransparency = 1
	view.Center, view.CenterName = center, centerName
	view.Arms = {}
	for index, branch in ARMS do
		local tone = TreeView.look(branch).Tone
		local button, icon, name = pill(branch, index, tone.Top)
		TreeView.setIcon(icon, branch)
		local count = text(button, "CountLabel", 0, 0, 19, { Flow = true, Clean = true, Color = tone.Top })
		count.LayoutOrder = 3
		view.Arms[branch] = { Button = button, Name = name, Count = count }
	end
end

local function buildDetail(panel: Instance, view: any)
	local middle = INNER_W / 2
	local card = kit.slate(panel, "DetailFrame", CARD_X, CARD_Y, CARD_W, 600, 26)
	card.Active = true -- arkadaki altıgenlere basılmasın
	card.BackgroundTransparency = 0.06
	card.ZIndex = 4
	view.Card = card
	view.CardEdge = kit.border(card, WHITE, 4)
	local content = frame(card, "ContentFrame", CARD_PAD, CARD_PAD, INNER_W, 0)
	view.Content = content
	-- Işınlar kutunun içinde kalır (kit.tile görseli kutuya kırpar).
	local head = kit.tile(content, "HeadTile", "Grey", 0, 0, INNER_W, HEAD_H, 18)
	head.Rays.ImageTransparency = 0.6
	view.Head = head
	view.Disc = image(head.Frame, "ui_fx_disc", middle - 95, 134, 190, 44)
	view.HeroIcon = DesignKit.icon(head.Frame, middle - 78, 8, 156)
	view.HeroIcon.ZIndex = 2
	view.Name = text(content, "NameLabel", middle, HEAD_H + 34, 34, { Width = INNER_W, Phone = 40 })
	view.LevelBar = frame(content, "LevelBar", 0, HEAD_H + 62, INNER_W, 14)
	view.LevelCells = {}
	local most = 1
	for _, branch in Config.PassiveTree.Branches do
		most = math.max(most, branch.Tiers)
	end
	for index = 1, most do
		local cell = make("Frame", {
			Name = `Cell_{index}`,
			BackgroundColor3 = WHITE,
			BorderSizePixel = 0,
		}, view.LevelBar) :: Frame
		make("UICorner", { CornerRadius = UDim.new(0, 4) }, cell)
		table.insert(view.LevelCells, cell)
	end
	local function row(name: string, color: Color3?): (Frame, TextLabel, TextLabel)
		local item = kit.slate(content, name, 0, 0, INNER_W, ROW_H, 13)
		item.BackgroundColor3 = WHITE
		item.BackgroundTransparency = 0.92
		return item,
			text(item, "NameLabel", 16, ROW_H / 2, 19, { Align = "Left", Width = 140, Clean = true }),
			text(item, "ValueLabel", INNER_W - 16, ROW_H / 2, 19, {
				Align = "Right",
				Width = 190,
				Color = color,
				Clean = true,
			})
	end
	view.NowRow, view.NowTitle, view.NowValue = row("NowRow", DesignKit.GREEN)
	view.TotalRow, view.TotalTitle, view.TotalValue = row("TotalRow", nil)
	view.Description = text(
		content,
		"DescriptionLabel",
		middle,
		0,
		18,
		{ Width = INNER_W - 16, Color = LILAC, Clean = true, Lines = 2 }
	)
	view.Unlock = kit.gloss(content, "UnlockButton", "Green", 0, 0, INNER_W, UNLOCK_H, 31, "ui_i_gold", true)
	local inner = view.Unlock:FindFirstChild("ContentFrame") :: Frame
	view.UnlockIcon = inner:FindFirstChild("IconImage")
	view.UnlockIcon.Size = UDim2.fromOffset(38, 38)
	view.UnlockCost = text(inner, "CostLabel", 0, 0, 28, { Flow = true, Ink = Color3.fromRGB(12, 74, 23) })
	view.UnlockCost.LayoutOrder = 4
	view.NextTitle = text(content, "NextTitleLabel", middle, 0, 17, { Width = INNER_W, Color = LILAC, Clean = true })
	view.Next = {}
	for index = 1, MAX_NEXT do
		local button = make("TextButton", {
			Name = `Next_{index}`,
			BackgroundColor3 = WHITE,
			BackgroundTransparency = 0.92,
			Text = "",
		}, content) :: TextButton
		make("UICorner", { CornerRadius = UDim.new(0, 15) }, button)
		view.Next[index] = {
			Button = button,
			Icon = DesignKit.icon(button, 0, 0, 48),
			Name = text(button, "NameLabel", 0, 74, 15, { Width = 90, Clean = true, Lines = 2 }),
		}
	end
	view.Empty = text(
		card,
		"RequiresLabel",
		CARD_W / 2,
		EMPTY_H / 2,
		22,
		{ Width = CARD_W - 40, Color = LILAC, Clean = true, Lines = 3 }
	)
end

-- Kartın renkleri: başlık kutusu ve kenar, dalın renginde.
function TreeView.setTone(view: View, tone: DesignKit.CardColors)
	view.Head.Fill.Color = ColorSequence.new(tone.Top, tone.Bottom)
	view.Head.Dots.ImageColor3 = tone.Ink
	view.Head.Outline.Color = tone.Ink
	view.CardEdge.Color = tone.Top
end

-- Seviye çubuğu: dalın kademe sayısı kadar kutu; açılanlar dalın renginde, seçili kademe beyaz.
function TreeView.setLevel(view: View, tone: DesignKit.CardColors, owned: number, tiers: number, current: number)
	view.LevelBar.Visible = tiers > 1
	local step = (INNER_W + 4) / tiers
	for index, cell in view.LevelCells do
		cell.Visible = index <= tiers
		cell.Position = UDim2.fromOffset((index - 1) * step, 0)
		cell.Size = UDim2.fromOffset(step - 4, 14)
		cell.BackgroundColor3 = if index <= owned then tone.Top:Lerp(tone.Bottom, 0.35) else WHITE
		cell.BackgroundTransparency = if index <= owned or index == current then 0 else 0.86
	end
end

-- Aç düğmesi: "Aç [altın] fiyat", açılmışta "[tik] Açık", altın yetmiyorsa gri.
function TreeView.setUnlock(view: View, owned: boolean, affordable: boolean)
	DesignKit.setGloss(view.Unlock, if owned then "Blue" elseif affordable then "Green" else "Grey")
	DesignKit.setImage(view.UnlockIcon, if owned then "ui_g_check" else "ui_i_gold")
	view.UnlockIcon.BackgroundTransparency = 1
	view.UnlockIcon.LayoutOrder = if owned then 1 else 3
	view.UnlockCost.Visible = not owned
	view.Unlock:SetAttribute("Blocked", owned or not affordable)
end

-- Görünen parçaları alt alta dizer ve kartı içeriği kadar uzatır. count: "Açınca sırada" kutusu sayısı.
-- Telefonda kutularda sadece ikon durur (ad sığmaz).
function TreeView.layoutDetail(view: View, count: number, isPhone: boolean)
	if not view.Content.Visible then
		view.CardEdge.Color = CENTER_COLOR
		view.Card.Size = UDim2.fromOffset(CARD_W, EMPTY_H)
		return
	end
	local y = HEAD_H + (if view.LevelBar.Visible then 92 else 66)
	local function put(item: GuiObject, height: number, gap: number)
		if item.Visible then
			-- Satırlar üstten, yazı ve düğme ortadan tutunur.
			local x = item.Position.X.Offset
			item.Position = UDim2.fromOffset(x, y + height * item.AnchorPoint.Y)
			y += height + gap
		end
	end
	put(view.NowRow, ROW_H, 8)
	put(view.TotalRow, ROW_H, 8)
	put(view.Description, if isPhone then 68 else 50, 4)
	y += 8
	put(view.Unlock, UNLOCK_H, 18)
	put(view.NextTitle, 26, 8)
	local gap = 10
	local width = math.min((INNER_W - gap * (count - 1)) / math.max(count, 1), 181)
	local left = (INNER_W - width * count - gap * (count - 1)) / 2
	local iconSize = if isPhone then 76 else 48
	for index, item in view.Next do
		item.Button.Visible = index <= count
		item.Button.Position = UDim2.fromOffset(left + (index - 1) * (width + gap), y)
		item.Button.Size = UDim2.fromOffset(width, NEXT_H)
		item.Icon.Position = UDim2.fromOffset((width - iconSize) / 2, if isPhone then 10 else 5)
		item.Icon.Size = UDim2.fromOffset(iconSize, iconSize)
		item.Name.Visible = not isPhone
		item.Name.Position = UDim2.fromOffset(width / 2, 74)
		item.Name.Size = UDim2.fromOffset(width - 10, item.Name.Size.Y.Offset)
	end
	y += if count > 0 then NEXT_H else -10
	view.Card.Size = UDim2.fromOffset(CARD_W, y + CARD_PAD * 2)
end

function TreeView.build(screen: ScreenGui, onLayout: (DesignKit.Layout) -> ()): View
	local base = kit.screen(screen, "TreeFrame")
	local view: any = { Root = base.Root, Title = base.Title, CloseButton = base.Close }
	buildMap(base.Panel, view)
	view.GoldLabel = kit.coin(base, "Gold", "ui_i_gold")
	buildControls(base.Panel, base.Header, view)
	buildDetail(base.Panel, view)
	kit.follow(screen, onLayout)
	return view :: View
end

return TreeView
