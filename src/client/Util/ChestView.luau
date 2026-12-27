--!strict
-- Sandık Açma ekranının parçalarını kurar: beş sandık (ortadaki seçili), içinden çıkabilecekler, otomatik satış, açılış
-- sahnesi ve sonuç. Mantık ve animasyon ChestController'da; yardımcılar Util/DesignKit.
-- Sandık kareleri Util/ChestArt'ta; Sıradan, Nadir, Destansı ve Efsanevi'nin arka planı ve açılışı Util/ChestScene'de.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CardImages = require(ReplicatedStorage.Shared.Config.CardImages)
local Config = require(ReplicatedStorage.Shared.Config)
local ChestArt = require(script.Parent.ChestArt)
local ChestScene = require(script.Parent.ChestScene)
local DesignKit = require(script.Parent.DesignKit)
local UiBuild = require(script.Parent.UiBuild)

local make = UiBuild.make
local kit = DesignKit.new(1.18)
local text, frame, image = kit.text, DesignKit.frame, DesignKit.image
local WHITE = Color3.new(1, 1, 1)
local BRIGHT = Color3.fromRGB(255, 243, 107)

local ChestView = {}

ChestView.SEAT_W, ChestView.SEAT_H = 960, 480 -- sandık görselinin boyu (ölçek 1)
ChestView.UNIT = 960 / 7.9 -- animasyonda bir birim (sandık yaklaşık 3 birim geniş)
ChestView.PARTICLES = 30
ChestView.EXTRAS = 7 -- sandığın yanında çıkan fazladan eşya en fazla kaç tane gösterilir
ChestView.DROPS = 9
ChestView.LAYOUT = Vector2.new(1920, 1080)
local POSE_FRAMES = { 1, 2, 4, ChestArt.FULLY_OPEN }

export type Seat = {
	Frame: Frame, -- alt ortası sandığın durduğu yer
	Scale: UIScale,
	Stand: ImageLabel,
	Chest: ImageLabel,
	Hit: TextButton,
	Labels: Frame,
	Name: TextLabel,
	Count: TextLabel,
}
export type ItemCard = {
	Tile: DesignKit.Tile,
	Icon: ImageLabel,
	Label: TextLabel,
	Sold: Frame?,
	SoldLabel: TextLabel?,
	Scale: UIScale,
}
export type View = {
	Screen: DesignKit.Screen,
	Gold: TextLabel,
	Rays: ImageLabel,
	Scene: ChestScene.Scene,
	Seats: { Seat },
	Idle: Frame, -- seçme düzeni; açılışta gizlenir
	Previous: TextButton,
	Next: TextButton,
	Name: TextLabel,
	Count: TextLabel,
	Open: TextButton,
	OpenAll: TextButton,
	DropTitle: TextLabel,
	WeaponTitle: TextLabel,
	Drops: { ItemCard },
	AutoTitle: TextLabel,
	AutoHint: TextLabel,
	Auto: { { Button: TextButton, Label: TextLabel, Tile: DesignKit.Tile, Select: Frame } },
	Opening: Frame, -- açılış sahnesi
	Dark: Frame,
	Flash: Frame,
	Ring: Frame,
	RingStroke: UIStroke,
	Particles: { ImageLabel },
	Item: ImageLabel,
	Rarity: Frame,
	RarityLabel: TextLabel,
	ItemName: TextLabel,
	Stats: { { Frame: Frame, Name: TextLabel, Value: TextLabel } },
	StatsFrame: Frame,
	Actions: Frame,
	Equip: TextButton,
	Sell: TextButton,
	Again: TextButton,
	Back: TextButton,
	ExtraTitle: TextLabel,
	Extras: { ItemCard },
	SkipHint: TextLabel,
	Skip: TextButton,
	Multi: Frame,
	MultiTitle: TextLabel,
	MultiList: ScrollingFrame,
	MultiCards: { ItemCard },
	MultiNote: TextLabel,
	MultiDone: TextButton,
}

local function icon(parent: Instance, key: string, x: number, y: number, size: number): ImageLabel
	local object = image(parent, key, x, y, size)
	object.BackgroundTransparency = 1
	object.ScaleType = Enum.ScaleType.Fit
	object.ZIndex = 2
	return object
end

local function list(parent: Instance, gap: number)
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, gap),
	}, parent)
end

-- Sandığın duruşu: 1 kapalı, 2 aralık, 3 yarı açık, 4 açık. width, height: SEAT_W x SEAT_H'nin ezilmiş hali.
function ChestView.setFrame(chest: ImageLabel, rarity: string, pose: number, width: number, height: number)
	if ChestArt.isNew(rarity) then
		ChestArt.setFrame(chest, rarity, POSE_FRAMES[pose], width / ChestView.SEAT_W, height / ChestView.SEAT_H)
	else
		ChestArt.setOldFrame(chest, rarity, pose, width, height)
	end
	chest.BackgroundTransparency = 1
end

-- Eşya kartı: nadirlik renginde kutu, simge ve altında yazı.
function ChestView.itemCard(parent: Instance, name: string, x: number, y: number, w: number, h: number): ItemCard
	local tile = kit.tile(parent, name, "Common", x, y, w, h, 18)
	tile.Dots.Visible = false
	local size = math.min(w * 0.8, h - 40)
	return {
		Tile = tile,
		Icon = icon(tile.Frame, "ui_fx_none", (w - size) / 2, 4, size),
		Label = text(
			tile.Frame,
			"NameLabel",
			w / 2,
			h - 24,
			if w > 120 then 17 else 19,
			if w > 120 then { Width = w - 8, Lines = 2, Phone = 18.5, Tight = true } else { Width = w - 12 }
		),
		Sold = nil,
		SoldLabel = nil,
		Scale = make("UIScale", {}, tile.Frame) :: UIScale,
	}
end

function ChestView.setItem(card: ItemCard, itemId: string, rarity: string)
	local config = Config.Items[itemId] or Config.Weapons[itemId]
	DesignKit.setTile(card.Tile, rarity)
	ChestView.setIcon(card.Icon, itemId)
	local stroke = card.Label:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = DesignKit.TILE_COLORS[rarity].Ink
	end
	card.Tile.Frame.Visible = config ~= nil
end

-- Eşyanın ya da silahın simgesi; eşyanın görseli yoksa yuvasının simgesi.
function ChestView.setIcon(target: ImageLabel, itemId: string)
	local weaponIcon = CardImages.WeaponIcons[itemId]
	if weaponIcon then
		target.Image = weaponIcon
		target.BackgroundTransparency = 1
		return
	end
	local config = Config.Items[itemId]
	local asset = if config then config.IconAssetId else nil
	if asset and asset ~= "" and asset ~= "rbxassetid://0" then
		target.Image = asset
	elseif config then
		DesignKit.setImage(target, "ui_inv_i_" .. string.lower(config.Slot))
	else
		DesignKit.setImage(target, "ui_inv_i_weapon") -- ikonu henüz gelmemiş silah
	end
	target.BackgroundTransparency = 1
end

local function buildSeat(parent: Instance, index: number, rarity: string): Seat
	local w, h = ChestView.SEAT_W, ChestView.SEAT_H
	local seat = frame(parent, `Seat_{index}`, 0, 0, 640, h)
	seat.AnchorPoint = Vector2.new(0.5, 1)
	local stand = image(seat, "ui_chest3d_stand", 320 - 575 / 2, h - 120, 575, 165)
	ChestArt.styleStand(stand, rarity)
	ChestArt.setStand(stand, rarity, h, 0)
	local chest = image(seat, "ui_fx_none", 320, h, w, h)
	chest.ZIndex = 2
	ChestView.setFrame(chest, rarity, 1, w, h)
	local hit = make("TextButton", {
		Name = "SeatButton",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(90, 90),
		Size = UDim2.fromOffset(460, h - 50),
		Text = "",
		ZIndex = 4,
	}, seat) :: TextButton
	local labels = frame(parent, `SeatLabels_{index}`, 0, 0, 260, 80)
	labels.AnchorPoint = Vector2.new(0.5, 0)
	local ink = DesignKit.TILE_COLORS[rarity].Ink
	return {
		Frame = seat,
		Scale = make("UIScale", {}, seat) :: UIScale,
		Stand = stand,
		Chest = chest,
		Hit = hit,
		Labels = labels,
		Name = text(labels, "NameLabel", 130, 18, 27, { Width = 250, Ink = ink }),
		Count = text(labels, "CountLabel", 130, 50, 27, { Width = 200, Ink = ink, Color = BRIGHT }),
	}
end

local function arrow(parent: Instance, name: string, x: number, letter: string): TextButton
	local button = make("TextButton", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.86,
		Position = UDim2.fromOffset(x, 708),
		Size = UDim2.fromOffset(66, 66),
		Text = "",
	}, parent) :: TextButton
	make("UICorner", { CornerRadius = UDim.new(0, 20) }, button)
	text(button, "ArrowLabel", 33, 29, 44, { Width = 60, Clean = true }).Text = letter
	DesignKit.hover(button)
	return button
end

local function buildIdle(panel: Instance, view: any, options: { string })
	local idle = frame(panel, "IdleFrame", 0, 0, 1920, 1080)
	view.Idle = idle
	view.Previous = arrow(idle, "PreviousButton", 593, "‹")
	view.Next = arrow(idle, "NextButton", 1327, "›")
	view.Name = text(idle, "NameLabel", 960, 704, 54, { Width = 620 })
	view.Count = text(idle, "CountLabel", 960, 750, 24, { Width = 400, Clean = true, Color = DesignKit.LILAC })
	view.Open = kit.gloss(idle, "OpenButton", "Green", 660, 786, 250, 84, 37)
	view.OpenAll = kit.gloss(idle, "OpenAllButton", "Purple", 928, 786, 332, 84, 32)
	view.DropTitle = text(idle, "DropTitleLabel", 90, 914, 21, { Align = "Left", Width = 1150, Clean = true })
	view.WeaponTitle = text(idle, "WeaponTitleLabel", 90, 888, 21, { Align = "Left", Width = 1700, Clean = true })
	view.Drops = {}
	for index = 1, ChestView.DROPS do
		view.Drops[index] = ChestView.itemCard(idle, `Drop_{index}`, 90 + (index - 1) * 117, 940, 104, 108)
	end
	view.AutoTitle = text(idle, "AutoTitleLabel", 1270, 914, 21, { Align = "Left", Width = 560, Clean = true })
	view.AutoHint = text(idle, "AutoHintLabel", 1270, 1028, 18, {
		Align = "Left",
		Width = 560,
		Clean = true,
		Color = DesignKit.LILAC,
	})
	view.Auto = {}
	for index, option in options do
		local x = 1270 + (index - 1) * 114
		local button = make("TextButton", {
			Name = `Auto_{option}`,
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(x + 52, 968),
			Size = UDim2.fromOffset(104, 58),
			Text = "",
		}, idle) :: TextButton
		local tile = kit.tile(button, "TileFrame", if option == "None" then "Purple" else option, 0, 0, 104, 58, 15)
		tile.Dots.Visible, tile.Rays.Visible = false, false
		local select = frame(button, "SelectFrame", -7, -7, 118, 72)
		kit.border(select, WHITE, 4, 20)
		select.ZIndex = 7
		local label = text(button, "TitleLabel", 52, 29, 18, { Width = 94 })
		label.ZIndex = 8
		DesignKit.hover(button)
		view.Auto[index] = { Button = button, Label = label, Tile = tile, Select = select }
	end
end

local function buildOpening(panel: Instance, view: any)
	local opening = frame(panel, "OpeningFrame", 0, 0, 1920, 1080)
	opening.ZIndex = 6
	opening.Visible = false
	view.Opening = opening
	view.Particles = {}
	local gems = { "ui_soul_gem_epic", "ui_soul_gem_rare", "ui_soul_gem_uncommon" }
	for index = 1, ChestView.PARTICLES do
		local key = if index % 3 == 0 then gems[index // 3 % 3 + 1] else "ui_i_gold"
		local coin = icon(opening, key, 0, 0, if index % 3 == 0 then 44 else 58)
		coin.AnchorPoint = Vector2.new(0.5, 0.5)
		coin.Visible = false
		view.Particles[index] = coin
	end
	local ring = frame(opening, "RingFrame", 960, 520, 100, 100)
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	view.RingStroke = make("UIStroke", { Color = WHITE, Thickness = 20, Transparency = 1 }, ring)
	make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, ring)
	view.Ring = ring

	local item = icon(opening, "ui_fx_none", 960, 350, 380)
	item.AnchorPoint = Vector2.new(0.5, 0.5)
	item.ZIndex = 4
	view.Item = item
	view.Rarity, view.RarityLabel = kit.tag(opening, "RarityFrame", "Common", 855, 560, 210, 56, 28)
	view.ItemName = text(opening, "ItemNameLabel", 960, 676, 72, { Width = 1300 })
	local stats = frame(opening, "StatsFrame", 260, 738, 1400, 58)
	list(stats, 14)
	view.StatsFrame = stats
	view.Stats = {}
	for index = 1, 6 do
		local chip = kit.slate(stats, `Stat_{index}`, 0, 0, 0, 56, 15)
		chip.AutomaticSize = Enum.AutomaticSize.X
		chip.LayoutOrder = index
		make("UIPadding", { PaddingLeft = UDim.new(0, 22), PaddingRight = UDim.new(0, 22) }, chip)
		list(chip, 10)
		local name = text(chip, "NameLabel", 0, 0, 25, { Flow = true, Clean = true })
		local value = text(chip, "ValueLabel", 0, 0, 25, { Flow = true, Clean = true, Color = DesignKit.GREEN })
		value.LayoutOrder = 2
		view.Stats[index] = { Frame = chip, Name = name, Value = value }
	end
	local actions = frame(opening, "ActionsFrame", 360, 836, 1200, 90)
	list(actions, 20)
	view.Actions = actions
	view.Equip = kit.gloss(actions, "EquipButton", "Blue", 0, 0, 270, 84, 36)
	view.Sell = kit.gloss(actions, "SellButton", "Red", 0, 0, 270, 84, 36)
	view.Again = kit.gloss(actions, "AgainButton", "Green", 0, 0, 270, 84, 36)
	view.Back = kit.gloss(actions, "BackButton", "Grey", 0, 0, 270, 84, 36)
	for order, button in { view.Equip, view.Sell, view.Again, view.Back } do
		button.LayoutOrder = order
	end
	view.ExtraTitle =
		text(opening, "ExtraTitleLabel", 960, 952, 20, { Width = 700, Clean = true, Color = DesignKit.LILAC })
	view.Extras = {}
	for index = 1, ChestView.EXTRAS do
		view.Extras[index] = ChestView.itemCard(opening, `Extra_{index}`, 0, 972, 92, 92)
		view.Extras[index].Label.Visible = false
	end
	view.SkipHint = text(opening, "SkipLabel", 960, 1030, 22, { Width = 500, Clean = true })
	view.Skip = make("TextButton", {
		Name = "SkipButton",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(-2000, -1000),
		Size = UDim2.fromOffset(5920, 3080),
		Text = "",
		ZIndex = 9,
	}, opening)

	local multi = frame(panel, "MultiFrame", 0, 0, 1920, 1080)
	multi.ZIndex = 7
	multi.Visible = false
	view.Multi = multi
	view.MultiTitle = text(multi, "MultiTitleLabel", 960, 170, 62, { Width = 1300 })
	view.MultiList = make("ScrollingFrame", {
		Name = "ItemsFrame",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(195, 240),
		Size = UDim2.fromOffset(1530, 640),
		CanvasSize = UDim2.new(),
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = DesignKit.LILAC,
	}, multi)
	view.MultiCards = {}
	view.MultiNote = text(multi, "MultiNoteLabel", 960, 916, 26, { Width = 1000, Clean = true })
	view.MultiDone = kit.gloss(multi, "DoneButton", "Green", 825, 946, 270, 84, 36)
end

-- Toplu açılışın kartı; gerektikçe kurulur ve sonraki açılışlarda yeniden kullanılır.
function ChestView.multiCard(view: View, index: number): ItemCard
	local card = view.MultiCards[index]
	if card == nil then
		card = ChestView.itemCard(view.MultiList, `Item_{index}`, 0, 0, 146, 184)
		local sold = kit.slate(card.Tile.Frame, "SoldFrame", 0, 0, 146, 184, 18)
		sold.BackgroundTransparency = 0.25
		sold.ZIndex = 7
		icon(sold, "ui_i_gold", 49, 44, 48)
		card.Sold = sold
		card.SoldLabel = text(sold, "SoldLabel", 73, 116, 25, { Width = 130, Clean = true, Color = BRIGHT })
		view.MultiCards[index] = card
	end
	return card
end

function ChestView.build(screen: ScreenGui, rarities: { string }, autoOptions: { string }): View
	local base = kit.screen(screen, "ChestFrame")
	local panel = base.Panel
	local view: any = { Screen = base, Gold = kit.coin(base, "Gold", "ui_i_gold") }
	local dark = frame(panel, "DarkFrame", -2000, -1000, 5920, 3080)
	dark.BackgroundColor3 = Color3.fromRGB(30, 12, 90)
	view.Dark = dark
	local rays = icon(panel, "ui_fx_burst_soft", 960, 500, 1700)
	rays.AnchorPoint = Vector2.new(0.5, 0.5)
	rays.ZIndex = 1
	view.Rays = rays
	local scene = ChestScene.build(panel)
	view.Scene = scene
	local stage = frame(panel, "StageFrame", 0, 0, 1920, 1080)
	stage.ZIndex = 2
	view.Seats = {}
	for index, rarity in rarities do
		view.Seats[index] = buildSeat(stage, index, rarity)
		if rarity == "Rare" then
			ChestScene.attach(scene, view.Seats[index].Chest)
		end
	end
	buildIdle(panel, view, autoOptions)
	view.Idle.ZIndex = 3
	buildOpening(panel, view)
	local flash = frame(panel, "FlashFrame", -2000, -1000, 5920, 3080)
	flash.BackgroundColor3 = WHITE
	flash.ZIndex = 8
	view.Flash = flash
	kit.follow(screen, function()
		local scale = panel.AbsoluteSize.X / 1920
		if scale > 0 then
			ChestScene.resize(scene, screen.AbsoluteSize.X / scale, screen.AbsoluteSize.Y / scale)
		end
	end)
	return view :: View
end

return ChestView
