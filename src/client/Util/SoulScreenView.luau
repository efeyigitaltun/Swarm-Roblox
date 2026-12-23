--!strict
-- Soul çağırma ekranının parçalarını kurar ve yerleştirir (Figma "21 · Soul ekranı v3"). Mantık GachaController'da.
-- Her grup tasarım pikselinde (PC 1920x1080) bir kez kurulur; ekran değişince UIScale ile PC ya da telefon (844x390)
-- yerine taşınır. Soldaki gruplar sol kenara, sağdakiler sağ kenara tutunur.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SETTINGS = require(ReplicatedStorage.Shared.Config.SoulScreen)
local UiBuild = require(script.Parent.UiBuild)

local make = UiBuild.make

local PC = Vector2.new(1920, 1080)
local PHONE = Vector2.new(844, 390)
local PHONE_MAX_HEIGHT = 500
local LINE = 1.22 -- Montserrat satır yüksekliği / yazı boyu
local INK = Color3.fromRGB(18, 10, 44)
local YELLOW = Color3.fromRGB(255, 226, 122)
local CREAM = Color3.fromRGB(255, 233, 160)
local LILAC = Color3.fromRGB(201, 185, 255)
local FALLBACK = Color3.fromRGB(58, 40, 120) -- görseli henüz yüklenmemiş parça
local HEAVY = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
local BOLD = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.ExtraBold)

local ink = SETTINGS.RarityInk
local colors = SETTINGS.RarityColors

type Side = "Left" | "Center" | "Right"
type Place = { X: number, Y: number, Scale: number }
type Group = { Frame: Frame, Scale: UIScale, Side: Side, Pc: Place, Phone: Place }
type TextOptions = {
	Color: Color3?,
	Ink: Color3?,
	Align: ("Left" | "Right")?,
	Width: number?,
	Phone: number?, -- telefonda yazı boyu
	Plain: boolean?, -- kenarsız, ince
}

local SoulScreenView = {}
SoulScreenView.YELLOW, SoulScreenView.CREAM, SoulScreenView.LILAC = YELLOW, CREAM, LILAC

local groups: { Group } = {}
local texts: { { Label: TextLabel, Y: number, Size: number, Phone: number } } = {}
local strokes: { { Stroke: UIStroke, Size: number, Group: Group? } } = {}

-- Kurma yardımcıları -------------------------------------------------------------------------
local function frame(parent: Instance, name: string, x: number, y: number, w: number, h: number): Frame
	return make("Frame", {
		Name = name,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
	}, parent)
end

function SoulScreenView.setImage(target: ImageLabel | ImageButton, key: string)
	local id = SETTINGS.Images[key] or ""
	target.Image = id
	target.BackgroundTransparency = if id == "" and not string.find(key, "_fx_") then 0.25 else 1
end

local function image(parent: Instance, key: string, x: number, y: number, w: number, h: number?): ImageLabel
	local object = make("ImageLabel", {
		Name = key,
		BackgroundColor3 = FALLBACK,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h or w),
	}, parent) :: ImageLabel
	SoulScreenView.setImage(object, key)
	return object
end

local function icon(parent: Instance, x: number, y: number, size: number): ImageLabel
	return make("ImageLabel", {
		Name = "IconImage",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(size, size),
		ScaleType = Enum.ScaleType.Fit,
	}, parent)
end

-- Görünmez dokunma alanı: grubun tamamı düğme olur.
local function hit(parent: Instance, name: string): TextButton
	return make("TextButton", {
		Name = name,
		BackgroundTransparency = 1,
		Text = "",
		Size = UDim2.fromScale(1, 1),
		ZIndex = 5,
	}, parent)
end

local function groupOf(object: Instance): Group?
	for _, group in groups do
		if object:IsDescendantOf(group.Frame) then
			return group
		end
	end
	return nil
end

-- x: hizaya göre sol, orta ya da sağ; y: satırın ortası. Yazı satıra ve Width'e sığacak kadar küçülür.
local function text(
	parent: Instance,
	name: string,
	x: number,
	y: number,
	size: number,
	options: TextOptions?
): TextLabel
	local o: TextOptions = options or {}
	local align = o.Align
	local object = make("TextLabel", {
		Name = name,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(if align == "Left" then 0 elseif align == "Right" then 1 else 0.5, 0.5),
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(o.Width or 400, size * LINE),
		TextXAlignment = if align == "Left"
			then Enum.TextXAlignment.Left
			elseif align == "Right" then Enum.TextXAlignment.Right
			else Enum.TextXAlignment.Center,
		FontFace = if o.Plain then BOLD else HEAVY,
		TextColor3 = o.Color or Color3.new(1, 1, 1),
		TextScaled = true,
		Text = "",
		ZIndex = 3,
	}, parent) :: TextLabel
	table.insert(texts, { Label = object, Y = y, Size = size, Phone = o.Phone or size })
	if not o.Plain then
		local stroke = make("UIStroke", {
			Color = o.Ink or INK,
			LineJoinMode = Enum.LineJoinMode.Round,
		}, object) :: UIStroke
		table.insert(strokes, { Stroke = stroke, Size = size, Group = groupOf(object) })
	end
	return object
end

local function group(root: Instance, name: string, side: Side, w: number, h: number, pc: Place, phone: Place): Frame
	local object = frame(root, name, 0, 0, w, h)
	local scale = make("UIScale", {}, object) :: UIScale
	table.insert(groups, { Frame = object, Scale = scale, Side = side, Pc = pc, Phone = phone })
	return object
end

local function at(x: number, y: number, scale: number): Place
	return { X = x, Y = y, Scale = scale }
end

-- Yerleşim -------------------------------------------------------------------------------------
-- Dönen değer: karakterin ekrandaki yatay yeri (Util/SoulStage SetShare).
function SoulScreenView.layout(screen: ScreenGui): number
	local area = screen.AbsoluteSize
	if area.X <= 0 or area.Y <= 0 then
		return 0.18
	end
	local isPhone = area.Y <= PHONE_MAX_HEIGHT
	local base = if isPhone then PHONE else PC
	local fit = math.min(area.X / base.X, area.Y / base.Y)
	local top = (area.Y - base.Y * fit) / 2
	for _, item in groups do
		local place = if isPhone then item.Phone else item.Pc
		local x = if item.Side == "Left"
			then place.X * fit
			elseif item.Side == "Right" then area.X - (base.X - place.X) * fit
			else area.X / 2 + (place.X - base.X / 2) * fit
		-- Telefonda sol üstte Roblox'un kendi düğmeleri var: sekmeler onların sağından başlar.
		if isPhone and item.Frame.Name == "TabsFrame" then
			x = math.max(x, GuiService.TopbarInset.Min.X + 6)
		end
		if item.Frame.Name == "CloseFrame" then
			item.Frame.Visible = not isPhone
		elseif item.Frame.Name == "PhoneCloseFrame" then
			item.Frame.Visible = isPhone
		end
		item.Scale.Scale = place.Scale * fit
		item.Frame.Position = UDim2.fromOffset(math.round(x), math.round(top + place.Y * fit))
	end
	for _, item in texts do
		local size = if isPhone then item.Phone else item.Size
		item.Label.Size = UDim2.new(item.Label.Size.X, UDim.new(0, size * LINE))
	end
	for _, item in strokes do
		local scale = if item.Group then item.Group.Scale.Scale else fit
		item.Stroke.Thickness = math.max(item.Size * 0.13 * scale, 1)
	end
	return (if isPhone then 131 else 349) * fit / area.X
end

-- Parçalar --------------------------------------------------------------------------------------
export type Rate = {
	Percent: TextLabel,
	Name: TextLabel,
	Each: TextLabel,
	Count: TextLabel,
	Icons: { [string]: ImageButton },
}
export type Slot = {
	Card: ImageLabel,
	Icon: ImageLabel,
	Name: TextLabel,
	State: TextLabel,
	Coin: ImageLabel,
	Button: TextButton,
	RemoveButton: TextButton,
}
export type Action = {
	Frame: Frame,
	Card: ImageLabel,
	Icon: ImageLabel,
	Title: TextLabel,
	Sub: TextLabel,
	Button: TextButton,
}
export type Card = { Card: ImageLabel, Icon: ImageLabel, New: TextLabel, Button: TextButton, Selected: UIStroke }
export type View = {
	Root: Frame,
	EquipmentTab: TextButton,
	EquipmentLabel: TextLabel,
	SoulLabel: TextLabel,
	TicketsLabel: TextLabel,
	GoldLabel: TextLabel,
	RatesTitle: TextLabel,
	GuaranteeLabel: TextLabel,
	Rates: { [string]: Rate },
	Shards: { [string]: { Card: ImageLabel, Icon: ImageLabel, Label: TextLabel } },
	SlotsTitle: TextLabel,
	Slots: { Slot },
	Plate: Frame,
	PlateIcon: ImageLabel,
	PlateName: TextLabel,
	PlateHint: TextLabel,
	CloseLabel: TextLabel,
	CloseButton: TextButton,
	PhoneCloseButton: TextButton,
	PortalCore: ImageLabel,
	PortalRing: ImageLabel,
	Idle: Frame,
	IdleLabel: TextLabel,
	Reel: CanvasGroup,
	Pointer: ImageLabel,
	ReelCount: TextLabel,
	SkipButton: TextButton,
	ReelCards: { { Frame: Frame, Card: ImageLabel, Icon: ImageLabel } },
	Result: Frame,
	ResultIcon: ImageLabel,
	ResultName: TextLabel,
	ResultRarity: TextLabel,
	NewTag: ImageLabel,
	NewLabel: TextLabel,
	CopyTag: ImageLabel,
	CopyLabel: TextLabel,
	GainIcon: ImageLabel,
	GainLabel: TextLabel,
	Grid: Frame,
	GridCards: { Card },
	Flash: ImageLabel,
	Actions: { Action },
	AutoButton: TextButton,
	NoteLabel: TextLabel,
	FlyIcon: ImageLabel,
}

SoulScreenView.REEL_STEP = 150 -- şeritteki kartların aralığı
SoulScreenView.REEL_WIDTH = 720

local function buildTabs(root: Instance, view: any)
	local holder = group(root, "TabsFrame", "Left", 464, 64, at(44, 84, 1), at(12, 6, 0.445))
	local function tab(
		name: string,
		index: number,
		card: string,
		iconKey: string,
		active: boolean
	): (TextButton, TextLabel)
		local item = frame(holder, name, index * 238, 0, 226, 64)
		image(item, card, 0, 0, 226, 64)
		image(item, iconKey, 12, 1, 56).ImageTransparency = if active then 0 else 0.25
		local label = text(item, "TitleLabel", 143, 30, 24, {
			Width = 140,
			Color = if active then nil else LILAC,
			Ink = if active then ink.Rare else INK,
		})
		return hit(item, "Button"), label
	end
	view.EquipmentTab, view.EquipmentLabel = tab("EquipmentTab", 0, "ui_soul_tab_idle", "ui_i_equip", false)
	local _, soulLabel = tab("SoulTab", 1, "ui_soul_tab_on_soul", "ui_i_soul", true)
	view.SoulLabel = soulLabel
end

local function buildMoney(root: Instance, view: any)
	local holder = group(root, "CurrencyFrame", "Right", 464, 64, at(1412, 84, 1), at(590, 6, 0.445))
	image(holder, "ui_soul_bar_money", 0, 0, 226, 64)
	image(holder, "ui_soul_i_ticket", 10, 2, 60)
	view.TicketsLabel = text(holder, "TicketsLabel", 143, 32, 24, {
		Width = 140,
		Color = Color3.fromRGB(205, 234, 255),
		Ink = ink.Rare,
	})
	image(holder, "ui_soul_bar_money", 238, 0, 226, 64)
	image(holder, "ui_i_gold", 252, 6, 52)
	view.GoldLabel = text(holder, "GoldLabel", 381, 32, 24, { Width = 140, Color = YELLOW, Ink = ink.Legendary })
end

-- order: yukarıdan aşağıya nadirlikler; pool: nadirlik -> Soul ID'leri; pity: { Rarity, Every }.
local function buildRates(root: Instance, view: any, order: { string }, pool: { [string]: { string } }, pity: { any })
	local holder = group(root, "RatesFrame", "Right", 472, 800, at(1408, 150, 1), at(651.8, 36, 0.385))
	image(holder, "ui_soul_rates_panel", 0, 0, 472, 800)
	view.RatesTitle = text(holder, "TitleLabel", 236, 37, 23, { Color = YELLOW, Phone = 27 })
	view.Rates = {}
	for index, rarity in order do
		local key = string.lower(rarity)
		local row = frame(holder, `Rate_{rarity}`, 20, 64 + (index - 1) * 114, 432, 102)
		local framed = rarity == "Mythic" or rarity == "Legendary" -- süslü çerçeve satırdan taşar
		if framed then
			image(row, `ui_soul_row_{key}`, -8, -8, 448, 118)
		else
			image(row, `ui_soul_row_{key}`, 0, 0, 432, 102)
		end
		image(row, `ui_soul_gem_{key}`, 13, 6, 40)
		local rate: Rate = {
			Name = text(row, "NameLabel", 60, 27, 22, { Align = "Left", Width = 184, Ink = ink[rarity], Phone = 27 }),
			Percent = text(row, "PercentLabel", 416, 27, 30, {
				Align = "Right",
				Width = 100,
				Ink = ink[rarity],
				Phone = 34,
			}),
			Each = text(row, "EachLabel", 324, 28, 17, { Align = "Right", Width = 84, Plain = true, Phone = 20 }),
			Count = text(row, "CountLabel", 416, 71, 15, { Align = "Right", Width = 46, Plain = true, Phone = 18 }),
			Icons = {},
		}
		local souls = pool[rarity] or {}
		local gap = math.min(35.5, 355 / math.max(#souls, 1))
		for slot, soulId in souls do
			rate.Icons[soulId] = make("ImageButton", {
				Name = soulId,
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(15 + (slot - 1) * gap, 53),
				Size = UDim2.fromOffset(math.min(gap, 35), math.min(gap, 35)),
				ScaleType = Enum.ScaleType.Fit,
				ZIndex = 4,
			}, row) :: ImageButton
		end
		view.Rates[rarity] = rate
	end
	view.GuaranteeLabel = text(holder, "GuaranteeLabel", 22, 765, 17, {
		Align = "Left",
		Width = 180,
		Color = YELLOW,
		Phone = 20,
	})
	for index, rule in pity do
		local x = 224 + (index - 1) * 80
		image(holder, `ui_soul_gem_{string.lower(rule.Rarity)}`, x, 749, 30)
		text(holder, `Pity_{rule.Rarity}`, x + 34, 765, 18, { Align = "Left", Width = 46, Phone = 21 }).Text =
			tostring(rule.Every)
	end
end

local function buildShards(root: Instance, view: any, order: { string })
	local holder = group(root, "ShardsFrame", "Right", 472, 104, at(1408, 948, 1), at(651.8, 343, 0.385))
	image(holder, "ui_soul_shard_strip", 0, 0, 472, 104)
	view.Shards = {}
	for index = #order, 1, -1 do
		local rarity = order[index]
		local cell = frame(holder, `Shard_{rarity}`, 16 + (#order - index) * 74, 12, 70, 76)
		view.Shards[rarity] = {
			Card = image(cell, "ui_soul_shard_cell", 0, 0, 70, 76),
			Icon = image(cell, `ui_soul_shard_{string.lower(rarity)}`, 10, 1, 50),
			Label = text(cell, "CountLabel", 35, 62, 20, { Width = 62, Color = colors[rarity], Phone = 24 }),
		}
	end
end

local function buildSlots(root: Instance, view: any, count: number)
	local holder = group(root, "SoulSlotsFrame", "Center", 740, 240, at(630, 710, 1), at(245, 263, 0.5))
	image(holder, "ui_soul_slot_panel", 0, 0, 740, 240)
	view.SlotsTitle = text(holder, "TitleLabel", 370, 31, 22, { Color = YELLOW, Phone = 26 })
	view.Slots = {}
	for index = 1, count do
		local cell = frame(holder, `SoulSlot_{index}`, 16 + (index - 1) * 144, 52, 132, 160)
		local slot: Slot = {
			Card = image(cell, "ui_soul_slot_empty", 0, 0, 132, 160),
			Icon = icon(cell, 21, 3, 90),
			Name = text(cell, "NameLabel", 66, 104, 17, { Width = 116, Ink = ink.Epic, Phone = 19 }),
			State = text(cell, "StateLabel", 66, 140, 18, { Width = 116, Phone = 21 }),
			Coin = image(cell, "ui_i_gold", 14, 123, 33),
			Button = hit(cell, "Button"),
			RemoveButton = make("TextButton", {
				Name = "RemoveButton",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(118, 14),
				Size = UDim2.fromOffset(34, 34),
				BackgroundColor3 = Color3.fromRGB(214, 48, 66),
				FontFace = HEAVY,
				Text = "X",
				TextColor3 = Color3.new(1, 1, 1),
				TextSize = 18,
				ZIndex = 6,
			}, cell),
		}
		make("UICorner", { CornerRadius = UDim.new(0, 10) }, slot.RemoveButton)
		make("UIStroke", {
			Color = ink.Mythic,
			Thickness = 2,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}, slot.RemoveButton)
		table.insert(view.Slots, slot)
	end
end

local function buildStage(root: Instance, view: any, gridCount: number)
	local holder = group(root, "StageFrame", "Center", 700, 480, at(650, 104, 1), at(287, 17, 0.405))
	view.PortalCore = image(holder, "ui_fx_portal_idle_core", 90, -20, 520)
	view.PortalRing = image(holder, "ui_fx_portal_idle_ring", 110, 0, 480)

	local idle = frame(holder, "IdleFrame", 0, 0, 700, 480)
	image(idle, "ui_i_soul", 222, 86, 256)
	view.Idle = idle
	view.IdleLabel = text(idle, "TitleLabel", 350, 394, 40, { Width = 460, Ink = ink.Rare, Phone = 46 })

	local reel = make("CanvasGroup", {
		Name = "ReelFrame",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(-10, 125),
		Size = UDim2.fromOffset(SoulScreenView.REEL_WIDTH, 170),
		Visible = false,
	}, holder) :: CanvasGroup
	make("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.22, 0),
			NumberSequenceKeypoint.new(0.78, 0),
			NumberSequenceKeypoint.new(1, 1),
		}),
	}, reel)
	view.Reel = reel
	view.ReelCards = {}
	-- Görünen genişlik 720 / 150 = 5 kart; bir de kenardan giren. Kartlar dönerek yeniden kullanılır.
	for index = 1, 7 do
		local cell = frame(reel, `Card_{index}`, 0, 10, 136, 150)
		table.insert(view.ReelCards, {
			Frame = cell,
			Card = image(cell, "ui_card_common", 0, 0, 136, 150),
			Icon = icon(cell, 10, 8, 116),
		})
	end
	view.Pointer = image(holder, "ui_soul_pointer", 320, 88, 60, 44)
	view.Pointer.Visible = false
	view.ReelCount = text(holder, "ReelCountLabel", 350, 336, 30, { Width = 200, Color = YELLOW, Phone = 36 })
	view.SkipButton = hit(holder, "SkipButton")
	view.SkipButton.Visible = false

	local result = frame(holder, "ResultFrame", 0, 0, 700, 480)
	result.Visible = false
	view.Result = result
	view.ResultIcon = icon(result, 205, 40, 290)
	view.ResultName = text(result, "NameLabel", 350, 374, 46, { Width = 640, Phone = 52 })
	view.ResultRarity = text(result, "RarityLabel", 350, 420, 27, { Phone = 32 })
	view.NewTag = image(result, "ui_soul_new", 462, 66, 132, 49)
	view.NewLabel = text(view.NewTag, "Label", 66, 22, 25, { Width = 112, Ink = ink.Uncommon })
	view.CopyTag = image(result, "ui_soul_tag_copy", 478, 66, 150, 49)
	view.CopyLabel = text(view.CopyTag, "Label", 75, 22, 24, { Width = 126, Ink = ink.Epic })
	view.GainIcon = image(result, "ui_soul_shard_common", 548, 146, 84)
	view.GainLabel = text(result, "GainLabel", 640, 190, 38, { Align = "Left", Width = 110 })

	local grid = frame(holder, "GridFrame", -10, 60, 720, 340)
	grid.Visible = false
	view.Grid = grid
	view.GridCards = {}
	for index = 1, gridCount do
		local column, line = (index - 1) % 5, (index - 1) // 5
		local cell = frame(grid, `Card_{index}`, 4 + column * 144, line * 172, 136, 150)
		local card: Card = {
			Card = image(cell, "ui_card_common", 0, 0, 136, 150),
			Icon = icon(cell, 10, 6, 116),
			New = text(cell, "TagLabel", 68, 132, 22, { Width = 124, Phone = 26 }),
			Button = hit(cell, "Button"),
			Selected = make("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 3, Enabled = false }, cell),
		}
		make("UICorner", { CornerRadius = UDim.new(0, 14) }, cell)
		table.insert(view.GridCards, card)
	end

	view.Flash = image(holder, "ui_fx_flash", -250, -360, 1200)
	view.Flash.ImageTransparency = 1
	view.Flash.ZIndex = 8
end

local function buildActions(root: Instance, view: any)
	local holder = group(root, "RollButtonsFrame", "Center", 732, 84, at(634, 610, 1), at(247, 214, 0.497))
	view.Actions = {}
	for index, name in { "Roll1Button", "Roll10Button", "EquipButton", "AgainButton" } do
		local item = frame(holder, name, ((index - 1) % 2) * 374, 0, 358, 84)
		local card = if index == 2
			then "ui_soul_roll_purple_wide"
			elseif index == 3 then "ui_soul_roll_green"
			else "ui_soul_roll_blue_wide"
		local dark = if index == 2 then ink.Epic elseif index == 3 then ink.Uncommon else ink.Rare
		table.insert(view.Actions, {
			Frame = item,
			Card = image(item, card, 0, 0, 358, 84),
			Icon = image(item, if index == 3 then "ui_i_equip" else "ui_soul_i_ticket", 16, 6, 68),
			Title = text(item, "TitleLabel", 212, 29, 25, { Width = 240, Ink = dark, Phone = 28 }),
			Sub = text(item, "CostLabel", 212, 58, 18, { Width = 240, Ink = dark, Color = CREAM, Phone = 22 }),
			Button = hit(item, "Button"),
		})
	end
	view.NoteLabel = text(holder, "NoteLabel", 366, 42, 24, { Width = 700, Phone = 28 })
	view.NoteLabel.Visible = false

	local auto = group(root, "AutoRollFrame", "Center", 230, 44, at(885, 562, 1), at(371.8, 190, 0.497))
	view.AutoButton = make("TextButton", {
		Name = "AutoRollButton",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(46, 30, 104),
		FontFace = HEAVY,
		TextColor3 = LILAC,
		TextSize = 18,
		Text = "",
	}, auto)
	make("UICorner", { CornerRadius = UDim.new(0, 12) }, view.AutoButton)
	make("UIStroke", { Color = LILAC, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, view.AutoButton)
end

local function buildPlateAndClose(root: Instance, view: any)
	local plate = group(root, "EquippedSoulPlate", "Left", 340, 78, at(180, 952, 1), at(48, 344, 0.5))
	image(plate, "ui_soul_plate_name", 0, 0, 340, 78)
	view.Plate = plate
	view.PlateIcon = icon(plate, 22, 3, 68)
	view.PlateName = text(plate, "NameLabel", 206, 31, 25, { Width = 210, Ink = ink.Epic, Phone = 28 })
	view.PlateHint = text(plate, "HintLabel", 206, 56, 14.5, { Width = 210, Color = YELLOW, Plain = true, Phone = 18 })

	local close = group(root, "CloseFrame", "Center", 230, 60, at(885, 994, 1), at(885, 994, 1))
	view.CloseButton = hit(close, "CloseButton")
	image(close, "ui_btn_exit", 0, 0, 230, 60)
	view.CloseLabel = text(close, "TitleLabel", 115, 28, 25, { Width = 190, Ink = ink.Mythic })

	-- Telefonda sağ üstte küçük çarpı.
	local small = group(root, "PhoneCloseFrame", "Right", 32, 32, at(802, 4, 1), at(802, 4, 1))
	view.PhoneCloseButton = make("TextButton", {
		Name = "PhoneCloseButton",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(226, 52, 70),
		FontFace = HEAVY,
		TextColor3 = Color3.new(1, 1, 1),
		TextSize = 18,
		Text = "X",
	}, small)
	make("UICorner", { CornerRadius = UDim.new(0, 8) }, view.PhoneCloseButton)
	make("UIStroke", {
		Color = ink.Mythic,
		Thickness = 2,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, view.PhoneCloseButton)
end

function SoulScreenView.build(
	root: Frame,
	order: { string },
	pool: { [string]: { string } },
	pity: { any },
	slotCount: number,
	gridCount: number
): View
	local view: any = { Root = root }
	buildStage(root, view, gridCount)
	buildTabs(root, view)
	buildMoney(root, view)
	buildRates(root, view, order, pool, pity)
	buildShards(root, view, order)
	buildSlots(root, view, slotCount)
	buildActions(root, view)
	buildPlateAndClose(root, view)
	view.FlyIcon = make("ImageLabel", {
		Name = "FlyIcon",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		ScaleType = Enum.ScaleType.Fit,
		Visible = false,
		ZIndex = 20,
	}, root)
	return view :: View
end

return SoulScreenView
