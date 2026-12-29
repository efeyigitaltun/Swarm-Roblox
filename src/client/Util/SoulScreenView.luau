--!strict
-- Envanter ekranının Soul tarafını kurar: solda karakter ve kuşanılan Soul, ortada dönen Soul'lar (atlıkarınca), çağırma
-- düğmeleri ve Soul yuvaları, sağda oranlar ve shard'lar. Mantık GachaController'da; yardımcılar Util/DesignKit.

local TweenService = game:GetService("TweenService")

local DesignKit = require(script.Parent.DesignKit)
local TabSlide = require(script.Parent.TabSlide)
local UiBuild = require(script.Parent.UiBuild)

local make = UiBuild.make
local kit = DesignKit.new(1.3)
local text = kit.text
local frame, image, icon, hit = DesignKit.frame, DesignKit.image, DesignKit.icon, DesignKit.hit
local LILAC = DesignKit.LILAC
local WHITE = Color3.new(1, 1, 1)
local INK = Color3.fromRGB(21, 13, 48)
local NIGHT = Color3.fromRGB(18, 11, 42)
local EDGE = DesignKit.RARITY_EDGE
local RISE = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

local SoulScreenView = {}
SoulScreenView.setImage = DesignKit.setImage
SoulScreenView.layout = kit.layout

-- Parçalar --------------------------------------------------------------------------------------
export type Rate = {
	Percent: TextLabel,
	Name: TextLabel,
	Each: TextLabel,
	Count: TextLabel,
	Icons: { [string]: ImageButton },
	Gap: number, -- ikonların arası
}
-- Kuşanılan Soul'un bir statı: şimdiki değer, sonraki seviyedeki değer, aradaki artış.
export type StatRow = {
	Frame: Frame,
	Outline: UIStroke,
	Name: TextLabel,
	Now: TextLabel,
	Arrow: TextLabel,
	Next: TextLabel,
	Gain: TextLabel,
}
export type Slot = {
	Frame: Frame,
	Edge: UIGradient,
	Inner: UIGradient,
	Foot: UIGradient,
	Icon: ImageLabel,
	Lock: ImageLabel,
	Chains: Frame?, -- ilk gerektiğinde çizilir
	Coin: ImageLabel,
	State: TextLabel,
	Button: TextButton,
	RemoveButton: TextButton,
}
export type Seat = { Frame: Frame, Scale: UIScale, Disc: ImageLabel, Glow: ImageLabel, Icon: ImageLabel }
export type TrayCell = { Button: TextButton, Icon: ImageLabel, Disc: ImageLabel }
export type View = {
	Screen: DesignKit.Screen,
	Root: Frame,
	Title: TextLabel,
	Stage: Frame, -- karakterin yeri
	EquipmentTab: TextButton,
	EquipmentLabel: TextLabel,
	SoulLabel: TextLabel,
	TicketsLabel: TextLabel,
	GoldLabel: TextLabel,
	RatesTitle: TextLabel,
	DetailsButton: TextButton, -- mağazadaki tam oran listesi (Roblox kuralı)
	GuaranteeLabel: TextLabel,
	Rates: { [string]: Rate },
	Shards: { [string]: { Frame: Frame, Icon: ImageLabel, Label: TextLabel, Edge: UIStroke } },
	SlotsTitle: TextLabel,
	Slots: { Slot },
	Plate: Frame,
	PlateFill: UIGradient,
	PlateIcon: ImageLabel,
	PlateHint: TextLabel,
	PlateName: TextLabel,
	PlateTier: TextLabel,
	PlatePips: { Frame }, -- seviye çubukları
	PlateRows: { StatRow },
	PlateUpgrade: TextButton,
	PlateUpgradeIcon: ImageLabel,
	PlateUpgradeCost: TextLabel,
	PlateUpgradeHave: TextLabel,
	PlateMax: TextLabel, -- son seviyede düğmenin yerine
	LevelUpTitle: TextLabel,
	LevelUpGains: { TextLabel },
	CloseButton: TextButton,
	Rays: ImageLabel,
	Halo: ImageLabel,
	Seats: { Seat },
	Center: Frame, -- ortadaki Soul'un yeri (yutma buradan başlar)
	SkipButton: TextButton,
	NameLabel: TextLabel,
	RarityLabel: TextLabel,
	Tag: Frame,
	TagFill: UIGradient,
	TagLabel: TextLabel,
	TagIcon: ImageLabel,
	Tray: { TrayCell },
	Flash: ImageLabel,
	Actions: { TextButton },
	AutoButton: TextButton,
	NoteLabel: TextLabel,
	FlyIcon: ImageLabel,
}

local CENTER = Vector2.new(945, 322) -- ortadaki Soul
local SEATS = 9
-- Ortadan uzaklığa (0..4) göre yatay yer, boy ve görünürlük.
local PLACE_X = { 0, 196, 292, 346, 380 }
local PLACE_SCALE = { 1, 0.62, 0.42, 0.33, 0.26 }
local PLACE_ALPHA = { 1, 0.8, 0.5, 0.25, 0 }

local function sample(list: { number }, distance: number): number
	local index = math.clamp(distance, 0, #list - 1)
	local low = math.floor(index)
	local from = list[low + 1]
	return from + ((list[low + 2] or from) - from) * (index - low)
end

-- Bir Soul'u atlıkarıncada yerine koyar. offset: ortadan kaç Soul uzakta (kesirli); fade: yandakilerin soluklaşması 0..1.
function SoulScreenView.place(seat: Seat, offset: number, fade: number)
	local distance = math.abs(offset)
	local alpha = sample(PLACE_ALPHA, distance) * (1 - fade * math.min(distance, 1))
	seat.Frame.Visible = alpha > 0.02
	if not seat.Frame.Visible then
		return
	end
	seat.Frame.Position = UDim2.fromOffset(CENTER.X + math.sign(offset) * sample(PLACE_X, distance), CENTER.Y)
	seat.Scale.Scale = sample(PLACE_SCALE, distance)
	seat.Frame.ZIndex = 9 - math.min(math.round(distance * 2), 7)
	seat.Icon.ImageTransparency = 1 - alpha
	seat.Disc.ImageTransparency = 1 - alpha
	seat.Glow.ImageTransparency = 1 - alpha * 0.7
end

function SoulScreenView.fillSeat(seat: Seat, iconId: string, rarity: string)
	if seat.Icon.Image ~= iconId then
		seat.Icon.Image = iconId
		seat.Disc.ImageColor3 = EDGE[rarity].Top
		seat.Glow.ImageColor3 = EDGE[rarity].Bottom
	end
end

-- Oran satırındaki Soul: sahip olunan görünür, olmayan "?" olur (kim olduğu belli olmasın). spot: soldan sırası.
function SoulScreenView.setRateIcon(rate: Rate, soulId: string, iconId: string?, spot: number)
	local object = rate.Icons[soulId]
	object.Image = iconId or ""
	object.Position = UDim2.fromOffset(14 + (spot - 1) * rate.Gap, 50)
	local mystery = object:FindFirstChild("MysteryFrame") :: Frame
	mystery.Visible = iconId == nil
end

local function round(target: GuiObject, radius: number)
	make("UICorner", { CornerRadius = UDim.new(0, radius) }, target)
end

local function solid(parent: Instance, name: string, x: number, y: number, w: number, h: number, radius: number): Frame
	local object = frame(parent, name, x, y, w, h)
	object.BackgroundColor3 = WHITE
	object.BackgroundTransparency = 0
	round(object, radius)
	return object
end

local function fill(parent: Instance, rotation: number?): UIGradient
	return make("UIGradient", { Rotation = rotation or 90 }, parent)
end

-- order: yukarıdan aşağıya nadirlikler; pool: nadirlik -> Soul ID'leri.
local function buildRates(panel: Instance, view: any, order: { string }, pool: { [string]: { string } })
	view.RatesTitle = text(panel, "RatesTitleLabel", 1340, 178, 25, { Align = "Left", Width = 360, Clean = true })
	local details = make("TextButton", {
		Name = "DetailsButton",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.86,
		Position = UDim2.fromOffset(1768, 178),
		Size = UDim2.fromOffset(124, 38),
		Text = "",
	}, panel) :: TextButton
	round(details, 12)
	kit.mirror(
		details,
		text(details, "DetailsLabel", 62, 19, 16, { Width = 108, Clean = true, Phone = 20, Tight = true })
	)
	DesignKit.hover(details)
	view.DetailsButton = details
	view.Rates = {}
	for index, rarity in order do
		local tone = EDGE[rarity]
		local y = 206 + (index - 1) * 108
		local bar = solid(panel, `Bar_{rarity}`, 1340, y, 60, 98, 16)
		bar.BackgroundColor3 = tone.Top
		local row = solid(panel, `Rate_{rarity}`, 1344, y, 486, 98, 14)
		row.ZIndex = 2
		local gradient = fill(row, 0)
		gradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, tone.Bottom:Lerp(NIGHT, 0.15)),
			ColorSequenceKeypoint.new(0.45, tone.Bottom:Lerp(NIGHT, 0.55)),
			ColorSequenceKeypoint.new(1, NIGHT),
		})
		image(row, `ui_soul_gem_{string.lower(rarity)}`, 12, 8, 38).BackgroundTransparency = 1
		local rate: Rate = {
			Name = text(
				row,
				"NameLabel",
				64,
				28,
				22,
				{ Align = "Left", Width = 196, Clean = true, Phone = 25, Tight = true }
			),
			Percent = text(row, "PercentLabel", 468, 28, 29, {
				Align = "Right",
				Width = 100,
				Color = tone.Top,
				Clean = true,
			}),
			Each = text(row, "EachLabel", 362, 29, 15, { Align = "Right", Width = 92, Plain = true }),
			Count = text(row, "CountLabel", 468, 74, 17, { Align = "Right", Width = 60, Plain = true }),
			Icons = {},
			Gap = math.min(40, 392 / math.max(#(pool[rarity] or {}), 1)),
		}
		local souls = pool[rarity] or {}
		for slot, soulId in souls do
			local object = make("ImageButton", {
				Name = soulId,
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(14 + (slot - 1) * rate.Gap, 50),
				Size = UDim2.fromOffset(38, 42),
				ScaleType = Enum.ScaleType.Fit,
				ZIndex = 4,
			}, row) :: ImageButton
			local side = math.min(34, rate.Gap - 4)
			local mystery = solid(object, "MysteryFrame", (38 - side) / 2, (42 - side) / 2, side, side, 10)
			mystery.BackgroundColor3 = INK
			mystery.BackgroundTransparency = 0.3
			kit.border(mystery, tone.Top, 2).Transparency = 0.6
			local mark = text(mystery, "MysteryLabel", side / 2, side / 2, 20, {
				Width = side,
				Color = tone.Top,
				Clean = true,
				Phone = 22,
				Tight = true,
			})
			mark.Text = "?"
			rate.Icons[soulId] = object
		end
		view.Rates[rarity] = rate
	end
	view.Shards = {}
	for index = #order, 1, -1 do
		local rarity = order[index]
		local cell = kit.slate(panel, `Shard_{rarity}`, 1340 + (#order - index) * 83, 858, 75, 88, 16)
		local edge = kit.border(cell, EDGE[rarity].Top, 3)
		edge.Enabled = false
		view.Shards[rarity] = {
			Frame = cell,
			Icon = image(cell, `ui_soul_shard_{string.lower(rarity)}`, 16, 6, 44),
			Label = text(cell, "CountLabel", 37.5, 68, 19, { Width = 68, Clean = true }),
			Edge = edge,
		}
	end
end

-- Zincir koddan çizilir: önden görünen halkalar, aralarında yandan görünenler; koyu kenar kilitle aynı.
local CHAIN_LINKS, CHAIN_STEP, CHAIN_TURN = 7, 17, 33 -- halka sayısı, halkaların arası, eğim (derece)
local STEEL = ColorSequence.new(Color3.fromRGB(250, 252, 255), Color3.fromRGB(146, 160, 194))

local function buildChains(cell: Frame): Frame
	local holder = frame(cell, "ChainsFrame", 0, 0, 120, 88)
	holder.ZIndex = 2
	for _, turn in { CHAIN_TURN, -CHAIN_TURN } do
		local line = frame(holder, "ChainFrame", 60, 46, 140, 20)
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.Rotation = turn
		local function piece(name: string, x: number, w: number, h: number, layer: number): Frame
			local object = frame(line, name, x - w / 2, 10 - h / 2, w, h)
			object.ZIndex = layer
			return object
		end
		for index = 1, CHAIN_LINKS do
			local x = 70 + (index - (CHAIN_LINKS + 1) / 2) * CHAIN_STEP
			if index % 2 == 1 then
				kit.border(piece("RingEdgeFrame", x, 12, 4, 1), INK, 10, 2)
				local ring = kit.border(piece("RingFrame", x, 17, 9, 2), WHITE, 5, 4)
				make("UIGradient", { Color = STEEL, Rotation = 90 }, ring)
			else
				local edge = piece("PinEdgeFrame", x, 30, 14, 3)
				edge.BackgroundColor3, edge.BackgroundTransparency = INK, 0
				round(edge, 7)
				local pin = piece("PinFrame", x, 24, 8, 4)
				pin.BackgroundColor3, pin.BackgroundTransparency = WHITE, 0
				round(pin, 4)
				fill(pin).Color = STEEL
			end
		end
	end
	return holder
end

local function buildSlots(panel: Instance, view: any, count: number)
	view.SlotsTitle = text(panel, "SlotsTitleLabel", CENTER.X, 798, 21, { Color = LILAC, Plain = true })
	view.Slots = {}
	for index = 1, count do
		local cell = frame(panel, `SoulSlot_{index}`, 621 + (index - 1) * 132, 824, 120, 120)
		local shadow = solid(cell, "ShadowFrame", -3, 5, 126, 126, 16)
		shadow.BackgroundColor3 = INK
		shadow.BackgroundTransparency = 0.3
		local edge = solid(cell, "EdgeFrame", 0, 0, 120, 120, 13)
		kit.border(edge, INK, 3)
		local inner = solid(cell, "InnerFrame", 4, 4, 112, 112, 9)
		local lock = image(cell, "ui_i_padlock", 34, 16, 53, 63)
		lock.ZIndex = 3
		lock.BackgroundTransparency = 1
		local picture = icon(cell, 18, -2, 84)
		picture.ZIndex = 3
		local foot = solid(cell, "FootFrame", 4, 84, 112, 32, 8)
		foot.ZIndex = 4
		local line = frame(foot, "LineFrame", 0, 0, 112, 32)
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 5),
		}, line)
		local coin = image(line, "ui_i_gold", 0, 0, 24)
		local state = text(line, "StateLabel", 0, 0, 16, { Flow = true, Clean = true, Phone = 20, Tight = true })
		state.LayoutOrder = 2
		local button = hit(cell, "Button")
		local remove = make("TextButton", {
			Name = "RemoveButton",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(114, 6),
			Size = UDim2.fromOffset(32, 32),
			BackgroundColor3 = Color3.fromRGB(224, 52, 82),
			Text = "",
			ZIndex = 6,
		}, cell) :: TextButton
		kit.border(remove, INK, 3, 11)
		image(remove, "ui_g_close", 9, 9, 14).BackgroundTransparency = 1
		table.insert(view.Slots, {
			Frame = cell,
			Edge = fill(edge),
			Inner = fill(inner),
			Foot = fill(foot),
			Icon = picture,
			Lock = lock,
			Coin = coin,
			State = state,
			Button = button,
			RemoveButton = remove,
		})
	end
	view.GuaranteeLabel = text(panel, "GuaranteeLabel", CENTER.X, 726, 18, { Width = 640, Color = LILAC, Plain = true })
end

local GREEN_FOOT = ColorSequence.new(Color3.fromRGB(95, 220, 134), Color3.fromRGB(36, 168, 90))
local GOLD_FOOT = ColorSequence.new(Color3.fromRGB(255, 207, 85), Color3.fromRGB(239, 148, 23))

-- Yuvanın görünüşü. kind: "Soul" (icon ve rarity dolu), "Empty", "Gold" (altınla açılır), "Robux" (mağazadan açılır).
function SoulScreenView.setSlot(slot: Slot, kind: string, state: string, iconId: string?, rarity: string?)
	local tone = if rarity then EDGE[rarity] else nil
	slot.Icon.Visible = kind ~= "Gold" and kind ~= "Robux"
	slot.Lock.Visible = kind == "Gold" or kind == "Robux"
	slot.RemoveButton.Visible = kind == "Soul"
	slot.Coin.Visible = slot.Lock.Visible
	if kind == "Robux" and slot.Chains == nil then
		slot.Chains = buildChains(slot.Frame)
	end
	if slot.Chains then
		slot.Chains.Visible = kind == "Robux"
	end
	slot.State.Text = state
	slot.State.TextColor3 = WHITE
	if kind == "Soul" and tone then
		slot.Icon.Image = iconId or ""
		slot.Icon.ImageColor3, slot.Icon.ImageTransparency = WHITE, 0
		slot.Edge.Color = ColorSequence.new(tone.Top, tone.Bottom)
		slot.Inner.Color = ColorSequence.new(tone.Top:Lerp(WHITE, 0.12), tone.Bottom)
		slot.Foot.Color = GREEN_FOOT
	elseif kind == "Empty" then
		DesignKit.setImage(slot.Icon, "ui_g_flame")
		slot.Icon.BackgroundTransparency = 1
		slot.Icon.ImageColor3, slot.Icon.ImageTransparency = Color3.fromRGB(122, 104, 196), 0.3
		slot.Edge.Color = ColorSequence.new(Color3.fromRGB(104, 88, 176), Color3.fromRGB(66, 52, 126))
		slot.Inner.Color = ColorSequence.new(Color3.fromRGB(55, 42, 110), Color3.fromRGB(23, 16, 48))
		slot.Foot.Color = ColorSequence.new(Color3.fromRGB(59, 45, 120))
		slot.State.TextColor3 = LILAC
	elseif kind == "Gold" then
		DesignKit.setImage(slot.Lock, "ui_i_padlock_gold")
		DesignKit.setImage(slot.Coin, "ui_i_gold")
		slot.Edge.Color = ColorSequence.new(Color3.fromRGB(255, 212, 94), Color3.fromRGB(226, 130, 12))
		slot.Inner.Color = ColorSequence.new(Color3.fromRGB(140, 90, 26), Color3.fromRGB(51, 32, 15))
		slot.Foot.Color = GOLD_FOOT
		slot.State.TextColor3 = Color3.fromRGB(58, 31, 0)
	else
		DesignKit.setImage(slot.Lock, "ui_i_padlock")
		DesignKit.setImage(slot.Coin, "ui_soul_i_robux")
		slot.Edge.Color = ColorSequence.new(Color3.fromRGB(185, 196, 222), Color3.fromRGB(93, 104, 131))
		slot.Inner.Color = ColorSequence.new(Color3.fromRGB(78, 88, 122), Color3.fromRGB(31, 34, 56))
		slot.Foot.Color = GREEN_FOOT
	end
	slot.Lock.BackgroundTransparency = 1
end

local function buildSummon(panel: Instance, view: any, trayCount: number)
	view.Halo = image(panel, "ui_fx_glow", CENTER.X - 380, CENTER.Y - 290, 760, 580)
	view.Rays = image(panel, "ui_fx_burst_soft", CENTER.X - 450, CENTER.Y - 450, 900)
	view.Rays.ImageTransparency = 0.8
	view.Seats = {}
	for index = 1, SEATS do
		local cell = frame(panel, `Seat_{index}`, CENTER.X, CENTER.Y, 300, 300)
		cell.AnchorPoint = Vector2.new(0.5, 0.5)
		local seat: Seat = {
			Frame = cell,
			Scale = make("UIScale", {}, cell),
			Glow = image(cell, "ui_fx_glow", 0, 10, 300),
			Disc = image(cell, "ui_fx_disc", 52, 244, 196, 50),
			Icon = icon(cell, 19, 2, 262),
		}
		seat.Icon.ZIndex = 2
		table.insert(view.Seats, seat)
	end
	view.Center = frame(panel, "CenterFrame", CENTER.X - 131, CENTER.Y - 148, 262, 262)
	view.NameLabel = text(panel, "NameLabel", CENTER.X, 524, 42, { Width = 700, Clean = true })
	view.RarityLabel = text(panel, "RarityLabel", CENTER.X, 562, 21, { Clean = true })
	view.NameLabel.ZIndex, view.RarityLabel.ZIndex = 10, 10

	local tag = solid(panel, "TagFrame", 1032, 176, 0, 46, 16)
	tag.AutomaticSize = Enum.AutomaticSize.X
	tag.Rotation = 7
	tag.ZIndex = 10
	make("UIPadding", { PaddingLeft = UDim.new(0, 18), PaddingRight = UDim.new(0, 18) }, tag)
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 6),
	}, tag)
	view.Tag, view.TagFill = tag, fill(tag)
	view.TagLabel = text(tag, "TagLabel", 0, 0, 22, { Flow = true, Clean = true })
	view.TagIcon = image(tag, "ui_soul_shard_common", 0, 0, 32)
	view.TagIcon.LayoutOrder = 2

	view.Tray = {}
	for index = 1, trayCount do
		local button = make("TextButton", {
			Name = `Tray_{index}`,
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(CENTER.X - trayCount * 37 + (index - 1) * 74, 508),
			Size = UDim2.fromOffset(66, 72),
			Text = "",
			Visible = false,
			ZIndex = 10,
		}, panel) :: TextButton
		table.insert(view.Tray, {
			Button = button,
			Disc = image(button, "ui_fx_disc", 2, 54, 62, 16),
			Icon = icon(button, 3, 0, 60),
		})
	end

	view.SkipButton = make("TextButton", {
		Name = "SkipButton",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(560, 150),
		Size = UDim2.fromOffset(760, 440),
		Text = "",
		Visible = false,
		ZIndex = 12,
	}, panel) :: TextButton
	view.Flash = image(panel, "ui_fx_flash", CENTER.X - 380, CENTER.Y - 380, 760)
	view.Flash.ImageTransparency = 1
	view.Flash.ZIndex = 11
end

local function buildActions(panel: Instance, view: any)
	view.Actions = {}
	for index, name in { "Roll1Button", "Roll10Button", "EquipButton", "AgainButton" } do
		local left = index % 2 == 1
		local button =
			kit.soft(panel, name, if left then "Blue" else "Purple", if left then 640 else 952, 612, 302, 84, 27, {
				Icon = if index == 3 then "ui_inv_i_weapon" else "ui_soul_i_ticket",
				IconSize = if index >= 3 then 34 else 50,
			})
		table.insert(view.Actions, button)
	end
	view.NoteLabel = text(panel, "NoteLabel", CENTER.X, 652, 22, { Width = 640, Plain = true })
	view.NoteLabel.Visible = false
	view.AutoButton = kit.soft(panel, "AutoRollButton", "Grey", 1010, 748, 259, 44, 17)
end

-- Kuşanılan Soul kartı: ad, seviye çubukları, her statın şimdiki ve sonraki değeri, Yükselt düğmesi.
local PLATE_Y, PLATE_H = 762, 280
local PIPS = 5 -- en yüksek seviye (Config/Souls Tiers)
local STAT_ROWS = 2 -- bir seviyenin verdiği en fazla stat

local function buildStatRow(plate: Frame, index: number): StatRow
	local row = solid(plate, `StatRow_{index}`, 14, 116 + (index - 1) * 46, 424, 40, 11)
	row.BackgroundColor3 = INK
	row.BackgroundTransparency = 0.2
	local outline = kit.border(row, DesignKit.GREEN, 2)
	outline.Enabled = false
	local function value(name: string, x: number, size: number, width: number, color: Color3): TextLabel
		return text(row, name, x, 20, size, {
			Align = "Right",
			Width = width,
			Color = color,
			Clean = true,
			Phone = size * 1.15,
			Tight = true,
		})
	end
	return {
		Frame = row,
		Outline = outline,
		Name = text(
			row,
			"NameLabel",
			16,
			20,
			19,
			{ Align = "Left", Width = 176, Plain = true, Phone = 22, Tight = true }
		),
		Now = value("NowLabel", 262, 20, 68, LILAC),
		Arrow = value("ArrowLabel", 290, 24, 20, DesignKit.GREEN),
		Next = value("NextLabel", 356, 21, 64, DesignKit.GREEN),
		Gain = value("GainLabel", 414, 15, 54, DesignKit.GREEN),
	}
end

local function buildCharacter(panel: Instance, view: any)
	local plate = frame(panel, "EquippedSoulPlate", 84, PLATE_Y, 452, PLATE_H)
	local shadow = solid(plate, "ShadowFrame", -3, 5, 458, PLATE_H + 4, 18)
	shadow.BackgroundColor3 = INK
	shadow.BackgroundTransparency = 0.3
	local body = solid(plate, "BodyFrame", 0, 0, 452, PLATE_H, 16)
	view.PlateFill = fill(body, 15)
	kit.border(frame(plate, "EdgeFrame", 4, 4, 444, PLATE_H - 8), WHITE, 4, 12).Transparency = 0.84
	view.Plate = plate
	view.PlateIcon = icon(plate, 2, -40, 150)
	view.PlateIcon.ZIndex = 3
	view.PlateHint = text(plate, "HintLabel", 160, 26, 14, { Align = "Left", Width = 280, Plain = true })
	view.PlateName = text(plate, "NameLabel", 160, 54, 29, { Align = "Left", Width = 280, Clean = true })
	view.PlateTier = text(plate, "TierLabel", 160, 89, 18, { Align = "Left", Width = 104, Clean = true })
	view.PlatePips = {}
	for index = 1, PIPS do
		view.PlatePips[index] = solid(plate, `Pip_{index}`, 272 + (index - 1) * 32, 83, 27, 12, 6)
	end
	view.PlateRows = {}
	for index = 1, STAT_ROWS do
		view.PlateRows[index] = buildStatRow(plate, index)
	end
	local upgrade = kit.soft(plate, "UpgradeButton", "Green", 14, 211, 424, 56, 23, {
		Icon = "ui_soul_shard_common",
		IconSize = 34,
	})
	view.PlateUpgrade = upgrade
	-- Sıra: "Yükselt", shard, gereken, eldeki.
	local content = upgrade:FindFirstChild("ContentFrame") :: Frame
	view.PlateUpgradeIcon = content:FindFirstChild("IconImage")
	view.PlateUpgradeIcon.LayoutOrder = 3
	view.PlateUpgradeCost = text(content, "CostLabel", 0, 0, 23, { Flow = true, Clean = true })
	view.PlateUpgradeCost.LayoutOrder = 4
	view.PlateUpgradeHave = text(content, "HaveLabel", 0, 0, 16, { Flow = true, Plain = true })
	view.PlateUpgradeHave.LayoutOrder = 5
	view.PlateMax = text(plate, "MaxLabel", 226, 238, 22, { Color = DesignKit.YELLOW, Clean = true })

	view.LevelUpTitle = text(panel, "LevelUpLabel", 310, 178, 44, {
		Width = 420,
		Color = DesignKit.YELLOW,
		Ink = Color3.fromRGB(58, 31, 0),
	})
	view.LevelUpTitle.ZIndex, view.LevelUpTitle.Visible = 12, false
	view.LevelUpGains = {}
	for index = 1, STAT_ROWS do
		local gain = text(panel, `LevelUpGain_{index}`, 440, 330 + (index - 1) * 48, 28, {
			Align = "Left",
			Width = 300,
			Color = DesignKit.GREEN,
		})
		gain.ZIndex, gain.Visible = 12, false
		view.LevelUpGains[index] = gain
	end
end

local PIP_ON, PIP_OFF = Color3.fromRGB(255, 218, 72), Color3.fromRGB(20, 12, 50)
function SoulScreenView.setPips(view: View, tier: number, count: number)
	for index, pip in view.PlatePips do
		pip.Visible = index <= count
		pip.BackgroundColor3 = if index <= tier then PIP_ON else PIP_OFF
	end
end

-- nextValue nil: son seviye, sadece şimdiki değer yazılır.
function SoulScreenView.setStat(row: StatRow, name: string, now: string, nextValue: string?, gain: string?)
	row.Frame.Visible = true
	row.Name.Text = name
	row.Now.Text = if nextValue then now else ""
	row.Arrow.Text = if nextValue then "›" else ""
	row.Next.Text = nextValue or ""
	row.Gain.Text = if gain then `({gain})` else now
end

local levelUpToken = 0

-- "SEVİYE 3!" ve kazanılan statlar karakterin yanında belirir, yükselip söner; karttaki satırlar yeşil çerçeve alır.
function SoulScreenView.playLevelUp(view: View, title: string, gains: { string }, time: number)
	levelUpToken += 1
	local token = levelUpToken
	view.LevelUpTitle.Text = title
	local shown: { TextLabel } = { view.LevelUpTitle }
	for index, label in view.LevelUpGains do
		label.Visible = false
		if gains[index] then
			label.Text = gains[index]
			table.insert(shown, label)
		end
	end
	for _, row in view.PlateRows do
		row.Outline.Enabled = true
	end
	for index, label in shown do
		local home = if index == 1 then 178 else 330 + (index - 2) * 48
		local x = label.Position.X
		local stroke = label:FindFirstChildOfClass("UIStroke") :: UIStroke
		label.Visible = true
		label.TextTransparency, stroke.Transparency = 0, 0
		label.Position = UDim2.new(x, UDim.new(0, home + 40))
		TweenService:Create(label, RISE, { Position = UDim2.new(x, UDim.new(0, home)) }):Play()
		local fade = TweenInfo.new(time * 0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, time * 0.7)
		TweenService:Create(label, fade, { TextTransparency = 1 }):Play()
		TweenService:Create(stroke, fade, { Transparency = 1 }):Play()
	end
	task.delay(time, function()
		if token == levelUpToken then
			SoulScreenView.stopLevelUp(view)
		end
	end)
end

function SoulScreenView.stopLevelUp(view: View)
	levelUpToken += 1
	view.LevelUpTitle.Visible = false
	for _, label in view.LevelUpGains do
		label.Visible = false
	end
	for _, row in view.PlateRows do
		row.Outline.Enabled = false
	end
end

function SoulScreenView.setPlate(view: View, iconId: string, rarity: string)
	local tone = EDGE[rarity]
	view.PlateIcon.Image = iconId
	view.PlateFill.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, tone.Top),
		ColorSequenceKeypoint.new(0.42, tone.Bottom),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(27, 17, 64)),
	})
	DesignKit.setImage(view.PlateUpgradeIcon, `ui_soul_shard_{string.lower(rarity)}`)
end

function SoulScreenView.build(
	screen: ScreenGui,
	order: { string },
	pool: { [string]: { string } },
	slotCount: number,
	trayCount: number
): View
	local window = kit.screen(screen, "GachaFrame")
	local layers = TabSlide.layers(window.Panel)
	local view: any = { Screen = window, Root = window.Root, Title = window.Title, CloseButton = window.Close }
	view.EquipmentTab, view.EquipmentLabel = kit.tab(window, "EquipmentTab", false)
	local _, soulLabel = kit.tab(window, "SoulTab", true)
	view.SoulLabel = soulLabel
	view.GoldLabel = kit.coin(window, "Gold", "ui_i_gold")
	view.TicketsLabel = kit.coin(window, "Tickets", "ui_soul_i_ticket")
	view.Stage = frame(window.Panel, "StageFrame", 85, 170, 450, 560)
	buildSummon(layers.Middle, view, trayCount)
	buildCharacter(layers.Left, view)
	buildRates(layers.Right, view, order, pool)
	buildActions(layers.Middle, view)
	buildSlots(layers.Middle, view, slotCount)
	view.FlyIcon = make("ImageLabel", {
		Name = "FlyIcon",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		ScaleType = Enum.ScaleType.Fit,
		Visible = false,
		ZIndex = 20,
	}, window.Root)
	return view :: View
end

return SoulScreenView
