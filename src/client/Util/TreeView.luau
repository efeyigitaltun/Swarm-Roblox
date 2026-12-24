--!strict
-- Pasif Ağaç ekranının parçalarını kurar. Mantık PassiveTreeController'da.
--   MapFrame: sürüklenen ve yakınlaşan petek. Her kademe ayrı bir altıgen; altıgenler bitişik, çizgi yok.
--   DetailFrame: haritanın sağındaki seçili kademe. ZoomFrame: yakınlaştır, uzaklaştır, ortala. ArmsFrame: dört kolun sayaçları (basınca oraya gider).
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
local STROKE = 0.14 -- yazı kenarı / yazı boyu
local MAP_W, MAP_H = 1330, 1080 -- haritanın sürüklenen kısmı (sağı panel)
local DETAIL_X, DETAIL_Y, DETAIL_W = 1370, 130, 460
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
	card_skip = "ui_tree_i_skip",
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
	WeaponSlots: TextLabel,
	SoulSlots: TextLabel,
	Arms: { [string]: Arm },
	Content: Frame,
	Rays: ImageLabel,
	Disc: ImageLabel,
	HeroIcon: ImageLabel,
	Name: TextLabel,
	LevelBar: Frame,
	LevelCells: { Frame },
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
	ZoomIn: TextButton,
	ZoomOut: TextButton,
	Center: TextButton,
	CloseButton: TextButton,
}

local TreeView = {}
TreeView.ARMS = ARMS
TreeView.PHONE_SCALE = DesignKit.PHONE_SCREEN
TreeView.MAP_SIZE = Vector2.new(MAP_W, MAP_H)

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
	node.Button.ZIndex = if state == "Available" then math.clamp(500 - row, 2, 1000) else 1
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

-- Kenarlara doğru koyulaşan perde: harita başlığın ve panelin altında kaybolur.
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
	local map = frame(panel, "MapFrame", 0, 0, MAP_W, MAP_H)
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

	local select = image(canvas, "ui_node_select", 0, 0, HEX_W, HEX_H)
	select.AnchorPoint = Vector2.new(0.5, 0.5)
	select.BackgroundTransparency = 1
	select.ZIndex = 4
	select.Visible = false
	view.Select = select

	shade(panel, "TopShade", UDim2.fromOffset(-2000, -400), UDim2.fromOffset(3400, 590), 90, 0.86)
	shade(panel, "BottomShade", UDim2.fromOffset(-2000, 900), UDim2.fromOffset(3400, 600), -90, 0.88)
	-- Sağdaki panelin zemini; haritaya geçen tıklamayı da keser.
	shade(panel, "SideShade", UDim2.fromOffset(1190, -1000), UDim2.fromOffset(2600, 3080), 180, 0.93).Active = true
end

local function chip(parent: Instance, name: string, order: number, icon: string, branch: string?): TextLabel
	local box = kit.slate(parent, name, 0, 0, 0, 46, 13)
	box.AutomaticSize = Enum.AutomaticSize.X
	box.LayoutOrder = order
	make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 16) }, box)
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 8),
	}, box)
	local glyph = image(box, icon, 0, 0, 34)
	glyph.BackgroundTransparency = 1
	if branch then
		TreeView.setIcon(glyph, branch)
	end
	local label = text(box, "CountLabel", 0, 0, 19, { Flow = true, Clean = true })
	label.LayoutOrder = 2
	return label
end

local function buildControls(panel: Instance, header: Frame, view: any)
	local chips = frame(header, "SlotsFrame", 0, 0, 0, 60)
	chips.AutomaticSize = Enum.AutomaticSize.X
	chips.LayoutOrder = 2
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 12),
	}, chips)
	view.WeaponSlots = chip(chips, "WeaponSlotsFrame", 1, "ui_fx_none", "weapon_slot")
	view.SoulSlots = chip(chips, "SoulSlotsFrame", 2, "ui_i_soul", nil)

	local arms = frame(panel, "ArmsFrame", 90, 968, 940, 58)
	arms.ZIndex = 5
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 14),
	}, arms)
	view.Arms = {}
	for index, branch in ARMS do
		local tone = TreeView.look(branch).Tone
		local button = make("TextButton", {
			Name = branch,
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundColor3 = DesignKit.SLATE,
			BackgroundTransparency = 0.12,
			LayoutOrder = index,
			Size = UDim2.fromOffset(0, 58),
			Text = "",
		}, arms) :: TextButton
		kit.border(button, tone.Top, 4, 17)
		make("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 18) }, button)
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 9),
		}, button)
		TreeView.setIcon(DesignKit.icon(button, 0, 0, 40), branch)
		local name = text(button, "NameLabel", 0, 0, 19, { Flow = true, Clean = true })
		name.LayoutOrder = 2
		local count = text(button, "CountLabel", 0, 0, 19, { Flow = true, Clean = true, Color = tone.Top })
		count.LayoutOrder = 3
		view.Arms[branch] = { Button = button, Name = name, Count = count }
	end

	local zoom = frame(panel, "ZoomFrame", 1080, 966, 212, 60)
	zoom.ZIndex = 5
	view.ZoomIn = kit.gloss(zoom, "ZoomInButton", "Purple", 0, 0, 60, 60, 38)
	view.ZoomOut = kit.gloss(zoom, "ZoomOutButton", "Purple", 72, 0, 60, 60, 38)
	view.Center = kit.gloss(zoom, "CenterButton", "Purple", 144, 0, 60, 60, 38)
	view.ZoomIn.Text, view.ZoomOut.Text = "+", "–"
	image(view.Center, "ui_hex", 16, 11, 28, 31).BackgroundTransparency = 1
end

local function buildDetail(panel: Instance, view: any)
	local holder = frame(panel, "DetailFrame", DETAIL_X, DETAIL_Y, DETAIL_W, 850)
	holder.ZIndex = 4
	local content = frame(holder, "ContentFrame", 0, 0, DETAIL_W, 850)
	view.Content = content
	view.Rays = image(content, "ui_fx_burst_soft", -170, -250, 800, 800)
	view.Rays.ImageTransparency = 0.45
	view.Rays.ZIndex = 0
	view.Disc = image(content, "ui_fx_disc", 105, 222, 250, 62)
	view.HeroIcon = DesignKit.icon(content, 115, 14, 230)
	view.HeroIcon.ZIndex = 2
	view.Name = text(content, "NameLabel", 230, 324, 42, { Width = DETAIL_W, Phone = 46 })
	view.LevelBar = frame(content, "LevelBar", 0, 364, DETAIL_W, 20)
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
		make("UICorner", { CornerRadius = UDim.new(0, 5) }, cell)
		table.insert(view.LevelCells, cell)
	end
	local function row(name: string, y: number, color: Color3?): (Frame, TextLabel, TextLabel)
		local item = kit.slate(content, name, 0, y, DETAIL_W, 56, 15)
		return item,
			text(item, "NameLabel", 20, 28, 20, { Align = "Left", Width = 190, Clean = true, Phone = 25 }),
			text(item, "ValueLabel", DETAIL_W - 20, 28, 20, {
				Align = "Right",
				Width = 220,
				Color = color,
				Clean = true,
				Phone = 25,
			})
	end
	local _, nowTitle, nowValue = row("NowRow", 404, DesignKit.GREEN)
	view.NowTitle, view.NowValue = nowTitle, nowValue
	view.TotalRow, view.TotalTitle, view.TotalValue = row("TotalRow", 470, nil)
	view.Unlock = kit.gloss(content, "UnlockButton", "Green", 0, 552, DETAIL_W, 88, 36, "ui_i_gold", true)
	local inner = view.Unlock:FindFirstChild("ContentFrame") :: Frame
	view.UnlockIcon = inner:FindFirstChild("IconImage")
	view.UnlockIcon.Size = UDim2.fromOffset(42, 42)
	view.UnlockCost = text(inner, "CostLabel", 0, 0, 32, { Flow = true, Ink = Color3.fromRGB(12, 74, 23) })
	view.UnlockCost.LayoutOrder = 4
	view.NextTitle =
		text(content, "NextTitleLabel", 230, 672, 18, { Width = DETAIL_W, Color = LILAC, Clean = true, Phone = 23 })
	view.Next = {}
	for index = 1, MAX_NEXT do
		local button = make("TextButton", {
			Name = `Next_{index}`,
			BackgroundColor3 = DesignKit.SLATE,
			BackgroundTransparency = 0.35,
			Text = "",
		}, content) :: TextButton
		make("UICorner", { CornerRadius = UDim.new(0, 15) }, button)
		view.Next[index] = {
			Button = button,
			Icon = DesignKit.icon(button, 10, 11, 44),
			Name = text(button, "NameLabel", 62, 33, 17, { Align = "Left", Width = 90, Clean = true, Lines = 2 }),
		}
	end
	view.Description =
		text(content, "DescriptionLabel", 230, 796, 19, { Width = DETAIL_W, Color = LILAC, Clean = true, Lines = 2 })
	view.Empty = text(holder, "RequiresLabel", 230, 330, 25, { Width = 400, Color = LILAC, Clean = true, Lines = 5 })
end

-- Seviye çubuğu: dalın kademe sayısı kadar kutu; açılanlar dalın renginde, seçili kademe beyaz.
function TreeView.setLevel(view: View, tone: DesignKit.CardColors, owned: number, tiers: number, current: number)
	view.LevelBar.Visible = tiers > 1
	local step = (DETAIL_W + 4) / tiers
	for index, cell in view.LevelCells do
		cell.Visible = index <= tiers
		cell.Position = UDim2.fromOffset((index - 1) * step, 0)
		cell.Size = UDim2.fromOffset(step - 4, 20)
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

-- "Açınca sırada" kutularını yan yana dizer.
function TreeView.layoutNext(view: View, count: number)
	local gap = 10
	local width = math.min((DETAIL_W - gap * (count - 1)) / math.max(count, 1), 225)
	local left = (DETAIL_W - width * count - gap * (count - 1)) / 2
	for index, item in view.Next do
		item.Button.Visible = index <= count
		item.Button.Position = UDim2.fromOffset(left + (index - 1) * (width + gap), 694)
		item.Button.Size = UDim2.fromOffset(width, 66)
		item.Name.Size = UDim2.fromOffset(width - 68, item.Name.Size.Y.Offset)
	end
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
