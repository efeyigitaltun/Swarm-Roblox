--!strict
-- Mağaza ekranını kurar: farklı boylarda renkli ürün kartları, oran penceresi (sandıkta eşyalar, bilette Soul'lar ve
-- garanti çubukları) ve Soul ayrıntısı. Mantık ShopController'da; yardımcılar Util/DesignKit.
-- Kart yazıları: `UI.Shop.Card.<ürün Key'i>.Big / .Title / .Sub`.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Text = require(ReplicatedStorage.Shared.Localization.Text)
local DesignKit = require(script.Parent.DesignKit)
local SoulDetail = require(script.Parent.SoulDetail)
local UiBuild = require(script.Parent.UiBuild)

local kit = DesignKit.new(1.18)
local text, frame, image = kit.text, DesignKit.frame, DesignKit.image
local TILE = DesignKit.TILE_COLORS
local WHITE = Color3.new(1, 1, 1)
local BRIGHT = Color3.fromRGB(255, 243, 107)
local PAD = 20
local INK_DARK = Color3.fromRGB(20, 8, 58)

local ShopView = {}

export type Spec = {
	Row: number,
	Width: number,
	Color: string,
	Big: boolean?, -- büyük kart: simge solda, yazılar sağda
	Icon: { number }, -- x, y, boy
	Text: { number }?, -- yazıların x'i, y'si; büyük, ad, açıklama boyları
	Ribbon: { Key: string, Color: string, X: number, Y: number, W: number, Rotation: number }?,
}
export type Card = {
	Tile: DesignKit.Tile,
	Spec: Spec,
	Icon: ImageLabel,
	Big: TextLabel?,
	Title: TextLabel,
	Sub: TextLabel,
	Buy: TextButton,
	Odds: TextButton,
	Have: Frame,
	HaveLabel: TextLabel,
	Ribbon: TextLabel?,
}
export type SoulButton = { Button: TextButton, Icon: ImageLabel, Tick: ImageLabel }
export type RarityTile = {
	Tile: DesignKit.Tile,
	Rarity: string,
	Name: TextLabel,
	Percent: TextLabel,
	Each: TextLabel,
	Owned: TextLabel,
	Area: Frame,
	Souls: { [string]: SoulButton },
}
export type ItemTile = { Tile: DesignKit.Tile, Name: TextLabel, Icon: ImageLabel, Percent: TextLabel }
export type PityBar = { Name: TextLabel, Fill: Frame, Count: TextLabel }
export type Odds = {
	Root: Frame,
	Box: Frame,
	Heading: Frame,
	Icon: ImageLabel,
	Title: TextLabel,
	Close: TextButton,
	Souls: Frame,
	Rarities: { RarityTile },
	Pity: { PityBar },
	Items: Frame,
	ItemTiles: { ItemTile },
	BonusTitle: TextLabel,
	Bonus: { TextLabel }, -- fazladan eşyalar
	Weapons: { TextLabel }, -- silah nadirlikleri
	Buy: TextButton,
	Detail: DesignKit.Tile,
	DetailBack: TextButton,
	DetailIcon: ImageLabel,
	DetailName: TextLabel,
	DetailTags: { TextLabel },
	DetailRows: { SoulDetail.Row },
}
export type View = { Screen: DesignKit.Screen, Tickets: TextLabel, Gold: TextLabel, Odds: Odds }

local ROWS = { { Y = 196, H = 350 }, { Y = 622, H = 322 } }
local GAP, LEFT = 24, 90
-- Kart yerleri (tasarım pikseli). Bir satırdaki kartlar soldan sırayla dizilir; gizlenenin yeri kapanır.
local SPECS: { [string]: Spec } = {
	vip = {
		Row = 1,
		Width = 740,
		Color = "Gold",
		Big = true,
		Icon = { -12, -58, 390 },
		Text = { 384, 44, 84, 45, 21 },
		Ribbon = { Key = "PermanentTag", Color = "Red", X = -16, Y = -20, W = 124, Rotation = -6 },
	},
	tickets_10 = {
		Row = 1,
		Width = 476,
		Color = "Purple",
		Big = true,
		Icon = { -14, -50, 290 },
		Text = { 262, 58, 84, 42, 18 },
	},
	chest_mythic = {
		Row = 1,
		Width = 476,
		Color = "Red",
		Big = true,
		Icon = { -6, -44, 272 },
		Text = { 254, 68, 50, 44, 18 },
	},
	tickets_1 = { Row = 2, Width = 240, Color = "Blue", Icon = { 27, -34, 186 } },
	revive_stone = { Row = 2, Width = 240, Color = "Green", Icon = { 25, -34, 190 } },
	soul_slots = {
		Row = 2,
		Width = 464,
		Color = "Pink",
		Big = true,
		Icon = { -8, -52, 300 },
		Text = { 280, 30, 92, 37, 18 },
		Ribbon = { Key = "Bundle", Color = "Gold", X = 312, Y = -20, W = 104, Rotation = 5 },
	},
	soul_slot_4 = { Row = 2, Width = 220, Color = "Teal", Icon = { 20, -34, 180 } },
	soul_slot_5 = { Row = 2, Width = 220, Color = "Grey", Icon = { 20, -34, 180 } },
	auto_roll = { Row = 2, Width = 236, Color = "Indigo", Icon = { 23, -34, 190 } },
}
-- Yeni ürün eklenirse küçük kart olarak ikinci satıra girer.
local DEFAULT: Spec = { Row = 2, Width = 220, Color = "Blue", Icon = { 20, -34, 180 } }

local function sparkles(parent: Instance, w: number, h: number, count: number)
	for i = 0, count - 1 do
		kit.sparkle(parent, (i * 37 + 11) % 94 / 100 * w + 8, (i * 53 + 9) % 80 / 100 * h + 8, 14 + i % 3 * 8)
	end
end

local function oddsButton(parent: Instance, x: number, y: number, ink: Color3): TextButton
	local button = UiBuild.make("TextButton", {
		Name = "OddsButton",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = WHITE,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(44, 44),
		Text = "",
		ZIndex = 5,
	}, parent) :: TextButton
	kit.border(button, ink, 4, 13)
	text(button, "OddsLabel", 22, 22, 22, { Width = 40, Color = ink, Clean = true }).Text = "%"
	DesignKit.hover(button)
	return button
end

function ShopView.card(view: View, key: string): Card
	local spec = SPECS[key] or DEFAULT
	local row = ROWS[spec.Row]
	local w, h = spec.Width, row.H
	local tile = kit.tile(view.Screen.Panel, key, spec.Color, LEFT, row.Y, w, h)
	local object, ink = tile.Frame, TILE[spec.Color].Ink
	sparkles(object, w, h, if w > 400 then 9 else 5)
	if key == "vip" then
		for _, coin in { { 300, 262, 60, -18 }, { 392, 250, 52, 14 }, { 640, 20, 46, 20 }, { 24, 238, 58, 12 } } do
			local gold = image(object, "ui_i_gold", coin[1], coin[2], coin[3])
			gold.BackgroundTransparency, gold.Rotation = 1, coin[4]
		end
	end
	local glyph = DesignKit.icon(object, spec.Icon[1], spec.Icon[2], spec.Icon[3])
	glyph.ZIndex = 2
	local big: TextLabel? = nil
	local title: TextLabel, sub: TextLabel
	local place = spec.Text
	if place and spec.Row == 1 then
		local x, room = place[1], w - place[1] - 18
		local y = place[2] + place[3] / 2
		big = text(object, "BigLabel", x, y, place[3], {
			Align = "Left",
			Width = room,
			Ink = ink,
			Color = if key == "vip" then WHITE else BRIGHT,
		})
		y += (place[3] + place[4]) / 2 + 12
		title = text(object, "TitleLabel", x, y, place[4], {
			Align = "Left",
			Width = room,
			Ink = ink,
			Color = if key == "vip" then BRIGHT else WHITE,
		})
		y += place[4] / 2 + place[5] + 14
		sub = text(object, "SubLabel", x, y, place[5], { Align = "Left", Width = room, Ink = ink, Lines = 2 })
	elseif place then
		big =
			text(object, "BigLabel", place[1], 80, place[3], { Align = "Left", Width = 160, Ink = ink, Color = BRIGHT })
		title = text(object, "TitleLabel", 24, 198, place[4], { Align = "Left", Width = 290, Ink = ink })
		sub = text(object, "SubLabel", w - 24, 202, place[5], { Align = "Right", Width = 126, Ink = ink })
	else
		title = text(object, "TitleLabel", w / 2, 168, 25, { Width = w - 16, Ink = ink })
		sub = text(object, "SubLabel", w / 2, 208, 17, { Width = w - 20, Ink = ink, Lines = 2 })
	end
	local tall = if spec.Row == 1 then 78 else 62
	local left = if key == "vip" then 384 else 16
	local buy = kit.gloss(
		object,
		"BuyButton",
		"Green",
		left,
		h - tall - 16,
		w - left - 16,
		tall,
		if spec.Row == 1 then 43 else 28,
		"ui_soul_i_robux",
		true
	)
	buy.ZIndex = 4
	local odds = oddsButton(object, if spec.Row == 1 then w - 36 else w - 10, if spec.Row == 1 then 36 else 6, ink)
	local have, haveLabel = kit.tag(object, "HaveFrame", "Gold", w - 118, -20, 130, 38, 18)
	have.Rotation = 6
	local ribbon: TextLabel? = nil
	if spec.Ribbon then
		local r = spec.Ribbon
		local box, label = kit.tag(object, "RibbonFrame", r.Color, r.X, r.Y, r.W, 40, 21)
		box.Rotation = r.Rotation
		ribbon = label
	end
	return {
		Tile = tile,
		Spec = spec,
		Icon = glyph,
		Big = big,
		Title = title,
		Sub = sub,
		Buy = buy,
		Odds = odds,
		Have = have,
		HaveLabel = haveLabel,
		Ribbon = ribbon,
	}
end

function ShopView.writeCard(card: Card, key: string, name: string, desc: string)
	-- Kısa kart yazısı yoksa ürünün kendi adı ve açıklaması yazılır.
	local short = SPECS[key] ~= nil
	if card.Big then
		card.Big.Text = Text.Get(`UI.Shop.Card.{key}.Big`)
	end
	card.Title.Text = if short then Text.Get(`UI.Shop.Card.{key}.Title`) else name
	card.Sub.Text = if short then Text.Get(`UI.Shop.Card.{key}.Sub`) else desc
	if card.Ribbon and card.Spec.Ribbon then
		card.Ribbon.Text = Text.Get(`UI.Shop.{card.Spec.Ribbon.Key}`)
	end
end

-- Görünen kartları satırlarına dizer.
function ShopView.arrange(cards: { Card })
	local cursor = { LEFT, LEFT }
	for _, card in cards do
		local object = card.Tile.Frame
		if object.Visible then
			local row = card.Spec.Row
			object.Position = UDim2.fromOffset(cursor[row], ROWS[row].Y)
			cursor[row] += card.Spec.Width + GAP
		end
	end
end

-- Oran penceresi ---------------------------------------------------------------------------------
-- Nadirlik kartları: genişlik, yükseklik, Soul simgesi boyu, bir satırdaki Soul.
local RARITIES = {
	{ "Mythic", 570, 306, 150, 3 },
	{ "Legendary", 528, 306, 112, 4 },
	{ "Epic", 354, 306, 94, 3 },
	{ "Rare", 534, 220, 66, 7 },
	{ "Uncommon", 478, 220, 66, 6 },
	{ "Common", 440, 220, 60, 5 },
}

local function heading(parent: Instance, tone: Color3, w: number, big: boolean): (TextLabel, TextLabel)
	local size = if big then 28 else 23
	return text(
		parent,
		"NameLabel",
		if big then 64 else 58,
		36,
		size,
		{ Align = "Left", Width = w * 0.44, Ink = tone, Phone = size + 1, Tight = true }
	),
		text(parent, "PercentLabel", w - 18, 36, if big then 48 else 38, {
			Align = "Right",
			Width = w * 0.36,
			Phone = if big then 48 else 42,
			Color = BRIGHT,
			Ink = tone,
		})
end

local function rarityTiles(parent: Instance): { RarityTile }
	local tiles: { RarityTile } = {}
	local x, y = 0, 0
	for index, spec in RARITIES do
		local rarity, w, h = spec[1] :: string, spec[2] :: number, spec[3] :: number
		if index == 4 then
			x, y = 0, 326
		end
		local tile = kit.tile(parent, rarity, rarity, x, y, w, h, 24)
		local ink = TILE[rarity].Ink
		local big = h > 250
		if index <= 2 then
			sparkles(tile.Frame, w, h, 8)
		end
		if index == 1 then
			local glow = frame(tile.Frame, "GoldFrame", -6, -6, w + 12, h + 12)
			kit.border(glow, Color3.fromRGB(255, 207, 77), 4, 29)
		end
		image(tile.Frame, `ui_soul_gem_{string.lower(rarity)}`, 14, 14, if big then 46 else 38).BackgroundTransparency =
			1
		local name, percent = heading(tile.Frame, ink, w, big)
		tiles[index] = {
			Tile = tile,
			Rarity = rarity,
			Name = name,
			Percent = percent,
			Each = text(tile.Frame, "EachLabel", 18, h - 24, 18, { Align = "Left", Width = w * 0.5, Ink = ink }),
			Owned = text(
				tile.Frame,
				"OwnedLabel",
				w - 18,
				h - 24,
				18,
				{ Align = "Right", Width = w * 0.42, Ink = ink }
			),
			Area = frame(tile.Frame, "SoulsFrame", 12, 60, w - 24, h - 102),
			Souls = {},
		}
		x += w + PAD
	end
	return tiles
end

-- Nadirlik kartının içine Soul'ları ortalayarak dizer.
function ShopView.fillSouls(tile: RarityTile, souls: { { Id: string, Icon: string } })
	local size, per = 60, 6
	for _, spec in RARITIES do
		if spec[1] == tile.Rarity then
			size, per = spec[4] :: number, spec[5] :: number
		end
	end
	local w, h = tile.Area.Size.X.Offset, tile.Area.Size.Y.Offset
	local lines = math.ceil(#souls / per)
	size = math.min(size, h / lines, w / per)
	for index, soul in souls do
		local line, column = (index - 1) // per, (index - 1) % per
		local count = math.min(per, #souls - line * per)
		local gap = math.min(18, (w - count * size) / math.max(count - 1, 1))
		local left = (w - count * size - (count - 1) * gap) / 2
		local button = UiBuild.make("TextButton", {
			Name = soul.Id,
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(
				left + column * (size + gap) + size / 2,
				(h - lines * size) / 2 + line * size + size / 2
			),
			Size = UDim2.fromOffset(size, size),
			Text = "",
			ZIndex = 4,
		}, tile.Area) :: TextButton
		local glyph = DesignKit.icon(button, 0, 0, size)
		glyph.Image = soul.Icon
		local tickSize = math.clamp(size * 0.3, 22, 36)
		local tick = image(button, "ui_i_tick", size * 0.98 - tickSize, size - tickSize, tickSize)
		tick.BackgroundTransparency = 1
		DesignKit.hover(button)
		tile.Souls[soul.Id] = { Button = button, Icon = glyph, Tick = tick }
	end
end

local function pityBars(parent: Instance): { PityBar }
	local bars: { PityBar } = {}
	for index, rarity in { "Epic", "Legendary", "Mythic" } do
		local x = (index - 1) * 380
		local name = text(parent, `{rarity}PityLabel`, x, 592, 18, { Align = "Left", Width = 350, Clean = true })
		local track = frame(parent, `{rarity}PityFrame`, x, 612, 356, 36)
		track.BackgroundColor3 = Color3.fromRGB(24, 11, 69)
		track.BackgroundTransparency = 0
		kit.border(track, Color3.fromRGB(20, 8, 58), 4, 12)
		local fill = frame(track, "FillFrame", 0, 0, 0, 36)
		fill.BackgroundColor3 = WHITE
		fill.BackgroundTransparency = 0
		UiBuild.make("UICorner", { CornerRadius = UDim.new(0, 12) }, fill)
		UiBuild.make(
			"UIGradient",
			{ Color = ColorSequence.new(TILE[rarity].Top, TILE[rarity].Bottom), Rotation = 90 },
			fill
		)
		bars[index] = { Name = name, Fill = fill, Count = text(track, "CountLabel", 178, 18, 18, { Width = 320 }) }
	end
	return bars
end

local function buildDetail(box: Frame, w: number, h: number, odds: any)
	local tile = kit.tile(box, "DetailFrame", "Mythic", 0, 0, w, h, 34)
	tile.Frame.ZIndex = 6
	tile.Frame.Visible = false
	local object = tile.Frame
	local pad = image(object, "ui_fx_disc", 130, 548, 480, 112)
	pad.BackgroundTransparency = 1
	odds.Detail = tile
	odds.DetailIcon = DesignKit.icon(object, 125, 120, 490)
	odds.DetailIcon.ZIndex = 3
	odds.DetailName = text(object, "DetailNameLabel", 750, 112, 60, { Align = "Left", Width = 740 })
	odds.DetailTags = {}
	local tags = frame(object, "TagsFrame", 750, 162, 740, 48)
	UiBuild.make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 12),
	}, tags)
	for index = 1, 3 do
		local chip = kit.slate(tags, `Tag_{index}`, 0, 0, 0, 46, 13)
		chip.AutomaticSize = Enum.AutomaticSize.X
		chip.LayoutOrder = index
		UiBuild.make("UIPadding", { PaddingLeft = UDim.new(0, 18), PaddingRight = UDim.new(0, 18) }, chip)
		local label = text(chip, "TagLabel", 0, 0, 22, { Flow = true, Clean = true, Align = "Left" })
		label.Position = UDim2.fromScale(0, 0.5)
		odds.DetailTags[index] = label
	end
	odds.DetailRows = SoulDetail.build(kit, object, 750, 236, 740, 128, 21)
	local back = UiBuild.make("TextButton", {
		Name = "BackButton",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = WHITE,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(120, 62),
		Size = UDim2.fromOffset(180, 60),
		Text = "",
		ZIndex = 4,
	}, object) :: TextButton
	kit.border(back, INK_DARK, 5, 18)
	kit.mirror(back, text(back, "TitleLabel", 90, 30, 24, { Width = 160, Color = INK_DARK, Clean = true }))
	DesignKit.hover(back)
	odds.DetailBack = back
end

local function buildOdds(panel: Frame): Odds
	local w, h = 1560, 780
	local root = frame(panel, "OddsFrame", -2000, -2000, 5920, 5080)
	root.BackgroundColor3 = Color3.fromRGB(8, 4, 22)
	root.BackgroundTransparency = 0.34
	root.Active = true -- arkadaki kartlara basılmasın
	root.ZIndex = 9
	root.Visible = false
	local box = frame(root, "BoxFrame", 2180, 2000 + (1080 - h) / 2 + 24, w, h)
	local lip = frame(box, "LipFrame", -6, 6, w + 12, h + 18)
	lip.BackgroundColor3 = Color3.fromRGB(8, 4, 22)
	lip.BackgroundTransparency = 0.45
	UiBuild.make("UICorner", { CornerRadius = UDim.new(0, 40) }, lip)
	local face = frame(box, "FaceFrame", 0, 0, w, h)
	face.BackgroundColor3 = WHITE
	face.BackgroundTransparency = 0
	kit.border(face, INK_DARK, 6, 34)
	UiBuild.make(
		"UIGradient",
		{ Color = ColorSequence.new(Color3.fromRGB(90, 53, 201), Color3.fromRGB(42, 21, 112)), Rotation = 90 },
		face
	)
	kit.border(frame(box, "EdgeFrame", 6, 6, w - 12, h - 12), WHITE, 4, 28).Transparency = 0.76

	local odds: any = { Root = root, Box = box }
	odds.Heading = frame(box, "HeadingFrame", 0, -34, w, 128)
	UiBuild.make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 8),
	}, odds.Heading)
	odds.Icon = DesignKit.icon(odds.Heading, 0, 0, 124)
	odds.Title = text(odds.Heading, "OddsTitleLabel", 0, 0, 44, { Flow = true, Ink = INK_DARK })
	odds.Title.LayoutOrder = 2

	odds.Souls = frame(box, "SoulsFrame", 34, 96, w - 68, 650)
	odds.Rarities = rarityTiles(odds.Souls)
	odds.Pity = pityBars(odds.Souls)

	odds.Items = frame(box, "ItemsFrame", 34, 96, w - 68, 650)
	odds.ItemTiles = {}
	for index = 1, 12 do
		local tile = kit.tile(odds.Items, `Item_{index}`, "Mythic", 0, 0, 484, 252, 24)
		sparkles(tile.Frame, 484, 252, 5)
		local ink = TILE.Mythic.Ink
		odds.ItemTiles[index] = {
			Tile = tile,
			Name = text(tile.Frame, "NameLabel", 18, 34, 25, { Align = "Left", Width = 448, Ink = ink }),
			Icon = DesignKit.icon(tile.Frame, 167, 50, 150),
			Percent = text(tile.Frame, "PercentLabel", 242, 216, 40, { Color = BRIGHT, Ink = ink }),
		}
	end
	odds.BonusTitle = text(odds.Items, "BonusTitleLabel", 0, 564, 19, { Align = "Left", Width = 1500, Clean = true })
	-- Beş etiket satın alma düğmesinin soluna sığar (düğme x 1162'de başlar).
	local function chips(name: string, y: number): { TextLabel }
		local labels = {}
		for index = 1, 5 do
			local chip, label = kit.tag(odds.Items, `{name}_{index}`, "Common", (index - 1) * 230, y, 220, 38, 18)
			chip.Visible = false
			labels[index] = label
		end
		return labels
	end
	odds.Bonus = chips("Bonus", 584)
	odds.Weapons = chips("Weapon", 628)
	odds.Buy = kit.gloss(box, "OddsBuyButton", "Green", w - 34 - 330, 676, 330, 74, 38, "ui_soul_i_robux", true)

	buildDetail(box, w, h, odds)
	odds.Close = kit.gloss(box, "OddsCloseButton", "Red", w - 46, -18, 64, 64, 30)
	odds.Close.ZIndex = 8
	image(odds.Close, "ui_g_close", 18, 14, 28).BackgroundTransparency = 1
	return odds
end

-- Sandık oranları: eşyalar ve yanında çıkabilenler.
function ShopView.showItems(
	odds: Odds,
	items: { { Name: string, Icon: string?, Percent: string, Rarity: string } },
	bonus: { { Text: string, Rarity: string } },
	weapons: { { Text: string, Rarity: string } }
)
	odds.Items.Visible, odds.Souls.Visible = true, false
	assert(#items <= #odds.ItemTiles, "[UI] ShopGui: oran kartı yetmiyor")
	-- 6'dan çok eşya varsa kartlar küçülür (UIScale), dört sütun olur.
	local columns = if #items > 6 then 4 else 3
	local scale = if #items > 6 then 0.66 else 1
	for index, tile in odds.ItemTiles do
		local item = items[index]
		local object = tile.Tile.Frame
		object.Visible = item ~= nil
		if item then
			local column, line = (index - 1) % columns, (index - 1) // columns
			object.Position = UDim2.fromOffset(column * (1512 / columns), line * 272 * scale)
			DesignKit.setTile(tile.Tile, item.Rarity)
			tile.Name.Text, tile.Percent.Text = item.Name, item.Percent
			UiBuild.setIcon(object, item.Icon)
			local resize = object:FindFirstChildOfClass("UIScale") or UiBuild.make("UIScale", {}, object) :: UIScale
			resize.Scale = scale
		end
	end
	local function fill(labels: { TextLabel }, lines: { { Text: string, Rarity: string } })
		assert(#lines <= #labels, "[UI] ShopGui: ek ödül etiketi yetmiyor")
		for index, label in labels do
			local line = lines[index]
			local chip = label.Parent :: Frame
			chip.Visible = line ~= nil
			if line then
				DesignKit.setTag(chip, line.Rarity)
				label.Text = line.Text
			end
		end
	end
	fill(odds.Bonus, bonus)
	fill(odds.Weapons, weapons)
end

function ShopView.setPity(bar: PityBar, name: string, count: number, every: number)
	bar.Name.Text = name
	bar.Count.Text = `{count} / {every}`
	bar.Fill.Size = UDim2.fromOffset(math.clamp(count / every, 0, 1) * 356, 36)
	bar.Fill.Visible = count > 0
end

function ShopView.build(screen: ScreenGui): View
	local base = kit.screen(screen, "ShopFrame")
	local view: View = {
		Screen = base,
		Gold = kit.coin(base, "Gold", "ui_i_gold"),
		Tickets = kit.coin(base, "Tickets", "ui_soul_i_ticket"),
		Odds = buildOdds(base.Panel),
	}
	kit.follow(screen)
	return view
end

return ShopView
