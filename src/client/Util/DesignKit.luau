--!strict
-- Figma tasarımlarını koddan kurma yardımcıları (Soul ekranı, lobi menüsü, parti paneli, envanter).
-- Her grup tasarım pikselinde (PC 1920x1080) bir kez kurulur; ekran değişince UIScale ile PC ya da telefon (844x390)
-- yerine taşınır. "Left" gruplar sol kenara, "Right" gruplar sağ kenara, "Center" gruplar ortaya tutunur. Yeri nil olan
-- grup o ekranda gizlenir. Görsel ID'leri Config/UiImages'ta; boş ID'li parça düz renkle çizilir.
-- Lobi ekranları çerçevesizdir (kit.screen): oyun arkada bulanıklaşır ve kararır, içerik tasarım alanının tamamına
-- dağılır; solda başlık ve sekmeler, sağda para ve kapatma. Renkli kartlar kit.tile, düğmeler kit.gloss ve kit.soft.
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local IMAGES = require(ReplicatedStorage.Shared.Config.UiImages)
local Config = require(ReplicatedStorage.Shared.Config)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local Types = require(ReplicatedStorage.Shared.Types)
local UiBuild = require(script.Parent.UiBuild)

local make = UiBuild.make

local PC = Vector2.new(1920, 1080)
local PHONE = Vector2.new(844, 390)
local PHONE_MAX_HEIGHT = 500
local LINE = 1.22 -- Montserrat satır yüksekliği / yazı boyu
local PHONE_MIN_TEXT = 9.5 -- telefonda (844x390) en küçük yazı boyu, piksel
local STROKE = 0.13 -- yazı kenarı / yazı boyu
local INK = Color3.fromRGB(18, 10, 44)
local FALLBACK = Color3.fromRGB(58, 40, 120) -- görseli henüz yüklenmemiş parça
local HEAVY = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
local BOLD = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.ExtraBold)
local HOVER = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local FADE = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local TRAIL = TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, 0.15)
local HOVER_SCALE, PRESS_SCALE = 1.04, 0.96

export type Side = "Left" | "Center" | "Right"
export type Place = { X: number, Y: number, Scale: number }
type Group = { Frame: Frame, Scale: UIScale, Side: Side, Pc: Place?, Phone: Place? }
export type TextOptions = {
	Color: Color3?,
	Ink: Color3?,
	Align: ("Left" | "Right")?,
	Width: number?,
	Phone: number?, -- telefonda yazı boyu
	Plain: boolean?, -- kenarsız, ince
	Clean: boolean?, -- kenarsız, kalın
	Tight: boolean?, -- dar yer: telefonda en küçük boya büyütülmez, Phone boyunda kalır
	Flow: boolean?, -- kutusu yazı kadar geniş (yan yana dizilen parçalar)
	Lines: number?, -- birden çok satıra bölünen yazı (sığdırmak için küçülmez)
}
-- Çerçevesiz lobi ekranı.
export type Screen = {
	Root: Frame, -- açıp kapatılan parça
	Panel: Frame, -- içerik buraya, tasarım pikseliyle (1920x1080)
	Header: Frame, -- başlık ve sekmeler, soldan sağa
	Title: TextLabel,
	Money: Frame, -- para göstergeleri, sağdan sola
	Close: TextButton,
}
-- Renkli kart: gölge, renk geçişi, ışınlar, noktalar, parlak iç kenar.
export type Tile = {
	Frame: Frame, -- içerik buraya
	Face: Frame,
	Fill: UIGradient,
	Rays: ImageLabel,
	Dots: ImageLabel,
	Edge: Frame,
	Outline: UIStroke,
	Shade: Frame, -- kapalı ya da alınmış kartın karartması (başta gizli)
}
export type SoftOptions = { Icon: string?, IconSize: number?, Price: boolean? } -- Price: sağda altın ve PriceLabel
export type Bar = { Frame: Frame, Fill: Frame, Label: TextLabel }
export type Layout = { IsPhone: boolean, Fit: number, Area: Vector2 }

local DesignKit = {}
DesignKit.INK, DesignKit.HEAVY, DesignKit.BOLD, DesignKit.LINE = INK, HEAVY, BOLD, LINE
DesignKit.YELLOW = Color3.fromRGB(255, 226, 122)
DesignKit.CREAM = Color3.fromRGB(255, 233, 160)
DesignKit.LILAC = Color3.fromRGB(201, 185, 255)
DesignKit.ABILITY_BACK = Color3.fromRGB(58, 42, 108) -- yetenek ikonunun arkası (koyu ikonlar da seçilsin)
DesignKit.GREEN = Color3.fromRGB(141, 245, 130)
DesignKit.DIM = Color3.fromRGB(141, 127, 196)
DesignKit.WELL = Color3.fromRGB(33, 21, 79)
DesignKit.PHONE_SCREEN = PHONE.Y / PC.Y -- çerçevesiz ekranın telefondaki ölçeği
DesignKit.BACKDROP = Color3.fromRGB(14, 7, 40)

-- Renkli kart ve düğmeler (9 dilim). Yazı kenarı da rengin koyusudur.
local SKIN_INK: { [string]: Color3 } = {
	Green = Color3.fromRGB(4, 44, 22),
	Blue = Color3.fromRGB(10, 27, 82),
	Red = Color3.fromRGB(54, 3, 18),
	Orange = Color3.fromRGB(61, 18, 4),
	Purple = Color3.fromRGB(28, 7, 69),
	Gold = Color3.fromRGB(63, 31, 2),
	Grey = Color3.fromRGB(25, 28, 44),
}
DesignKit.SKIN_INK = SKIN_INK
-- Nadirlik -> canlı kart renkleri (üst, alt, kenar).
export type CardColors = { Top: Color3, Bottom: Color3, Ink: Color3 }
local function cardColors(top: number, bottom: number, ink: number): CardColors
	return {
		Top = Color3.fromHex(string.format("%06x", top)),
		Bottom = Color3.fromHex(string.format("%06x", bottom)),
		Ink = Color3.fromHex(string.format("%06x", ink)),
	}
end
DesignKit.CARD_COLORS = {
	Common = cardColors(0xd3dbf2, 0x7f8ab0, 0x262c48),
	Uncommon = cardColors(0x9cf56e, 0x1fa850, 0x064a24),
	Rare = cardColors(0x6fd2ff, 0x1f7df0, 0x0a2f78),
	Epic = cardColors(0xd18bff, 0x7a2cf0, 0x2f0a72),
	Legendary = cardColors(0xffe25a, 0xff961c, 0x7a3a00),
	Mythic = cardColors(0xff8078, 0xd81f4a, 0x5c0720),
} :: { [string]: CardColors }
-- Kart renkleri: nadirlikler ve adıyla seçilen renkler.
DesignKit.TILE_COLORS = {
	Red = cardColors(0xff7a6b, 0xd81f4a, 0x5c0720),
	Gold = cardColors(0xffe25a, 0xff9d1c, 0x7a3a00),
	Purple = cardColors(0xd18bff, 0x7a2cf0, 0x2f0a72),
	Blue = cardColors(0x6fd2ff, 0x1f7df0, 0x0a2f78),
	Green = cardColors(0x9cf56e, 0x1fa850, 0x064a24),
	Teal = cardColors(0x6ff2e2, 0x1295ad, 0x053f4c),
	Pink = cardColors(0xff9be8, 0xb42fd8, 0x4c0a62),
	Indigo = cardColors(0x8fa6ff, 0x3d46ea, 0x141a78),
	Orange = cardColors(0xffb15c, 0xec5a1c, 0x6b1f00),
	Grey = cardColors(0xa7aedb, 0x565f96, 0x20264a),
} :: { [string]: CardColors }
for rarity, colors in DesignKit.CARD_COLORS do
	DesignKit.TILE_COLORS[rarity] = colors
end
-- Nadirliğin koyu zemindeki çizgi, yazı ve kutu renkleri (üst, alt).
DesignKit.RARITY_EDGE = {
	Common = cardColors(0xaab4cc, 0x5d6883, 0x1c2036),
	Uncommon = cardColors(0x8fe56b, 0x2f9e48, 0x10321c),
	Rare = cardColors(0x53b9ff, 0x1d66d8, 0x101f4a),
	Epic = cardColors(0xb57bff, 0x6a2be0, 0x20104c),
	Legendary = cardColors(0xffc93d, 0xe2820c, 0x3a2208),
	Mythic = cardColors(0xff6470, 0xc41f40, 0x3d0c1c),
} :: { [string]: CardColors }
DesignKit.SLATE = Color3.fromRGB(16, 10, 38) -- koyu, yarı saydam kutular
DesignKit.ACTIVE = Color3.fromRGB(255, 207, 77) -- seçili süzgeç, sekme çizgisi

-- 241176 -> "241,176"
function DesignKit.number(value: number): string
	local digits = string.format("%d", math.max(value, 0))
	local grouped = string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")
	return (string.gsub(string.reverse(grouped), "^,", ""))
end

function DesignKit.at(x: number, y: number, scale: number): Place
	return { X = x, Y = y, Scale = scale }
end

function DesignKit.frame(parent: Instance, name: string, x: number, y: number, w: number, h: number): Frame
	return make("Frame", {
		Name = name,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
	}, parent)
end

function DesignKit.setImage(target: ImageLabel | ImageButton, key: string)
	local id = IMAGES[key] or ""
	target.Image = id
	target.BackgroundTransparency = if id == "" and not string.find(key, "_fx_") then 0.25 else 1
end

function DesignKit.image(parent: Instance, key: string, x: number, y: number, w: number, h: number?): ImageLabel
	local object = make("ImageLabel", {
		Name = key,
		BackgroundColor3 = FALLBACK,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h or w),
	}, parent) :: ImageLabel
	DesignKit.setImage(object, key)
	return object
end

function DesignKit.icon(parent: Instance, x: number, y: number, size: number): ImageLabel
	return make("ImageLabel", {
		Name = "IconImage",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(size, size),
		ScaleType = Enum.ScaleType.Fit,
	}, parent)
end

-- Her boyda kullanılabilen altın çerçeveli panel (köşeler bozulmaz, desen esner).
function DesignKit.panel(parent: Instance, x: number, y: number, w: number, h: number): ImageLabel
	local object = DesignKit.image(parent, "ui_inv_list_panel", x, y, w, h)
	object.ScaleType = Enum.ScaleType.Slice
	object.SliceCenter = Rect.new(48, 48, 592, 976) -- görsel Roblox'ta 640x1024
	object.SliceScale = 0.78
	object.Active = true -- arkadaki oyuna tıklanmasın
	return object
end

-- Görünmez dokunma alanı: grubun tamamı düğme olur.
function DesignKit.hit(parent: Instance, name: string): TextButton
	return make("TextButton", {
		Name = name,
		BackgroundTransparency = 1,
		Text = "",
		Size = UDim2.fromScale(1, 1),
		ZIndex = 5,
	}, parent)
end

-- Beyaz dişli simgesi (Ayarlar). Görsel yüklenmeden çerçevelerle çizilir: önce koyu kenar, üstüne beyazı.
function DesignKit.gear(parent: Instance, x: number, y: number, size: number): Frame
	local object = DesignKit.frame(parent, "GearFrame", x, y, size, size)
	local function piece(name: string, w: number, h: number, turn: number, radius: number, color: Color3)
		local part = DesignKit.frame(object, name, size / 2, size / 2, w, h)
		part.AnchorPoint = Vector2.new(0.5, 0.5)
		part.Rotation = turn
		part.BackgroundColor3 = color
		part.BackgroundTransparency = 0
		make("UICorner", { CornerRadius = UDim.new(0, radius) }, part)
	end
	for _, layer in { { Grow = size * 0.14, Color = INK }, { Grow = 0, Color = Color3.new(1, 1, 1) } } do
		for turn = 0, 135, 45 do
			piece("ToothFrame", size + layer.Grow, size * 0.24 + layer.Grow, turn, size * 0.06, layer.Color)
		end
		piece("DiscFrame", size * 0.74 + layer.Grow, size * 0.74 + layer.Grow, 0, size, layer.Color)
	end
	piece("HoleFrame", size * 0.34, size * 0.34, 0, size, INK)
	return object
end

-- Sandığın görseli (Config/Chests ID'si).
local CHEST_IMAGES: { [string]: string } = {
	Common = "ui_chest_common",
	Rare = "ui_chest_rare",
	Epic = "ui_chest_epic",
	Legendary = "ui_chest_legendary",
	Mythic = "ui_chest_mythic",
}
function DesignKit.chestImage(chestId: string): string
	local chest = Config.Chests.Types[chestId]
	return if chest then CHEST_IMAGES[chest.Rarity] or "ui_i_bag" else "ui_i_bag"
end

-- Ödülün parçaları, görseliyle: altın, bilet, sandıklar.
export type RewardPart = { Image: string, Count: number }
function DesignKit.rewardParts(reward: Types.DailyReward): { RewardPart }
	local parts: { RewardPart } = {}
	if reward.Gold then
		table.insert(parts, { Image = "ui_i_gold", Count = reward.Gold })
	end
	if reward.RollTickets then
		table.insert(parts, { Image = "ui_soul_i_ticket", Count = reward.RollTickets })
	end
	for chestId, count in reward.Chests or {} do
		table.insert(parts, { Image = DesignKit.chestImage(chestId), Count = count })
	end
	return parts
end

-- Ödülün yazısı: "250", "2 Bilet", "Nadir Sandık", "2x Nadir Sandık".
function DesignKit.rewardText(part: RewardPart): string
	if part.Image == "ui_i_gold" then
		return DesignKit.number(part.Count)
	elseif part.Image == "ui_soul_i_ticket" then
		return if part.Count == 1 then Text.Get("UI.Reward.Ticket") else Text.Format("UI.Reward.Tickets", part.Count)
	end
	local rarity = "Common"
	for name, image in CHEST_IMAGES do
		rarity = if image == part.Image then name else rarity
	end
	local chest = Text.Format("UI.Chest.Name", Text.Get(`Rarity.{rarity}`))
	return if part.Count == 1 then chest else `{part.Count}x {chest}`
end

-- Ödül düğmesi: alınabilir (yeşil, simgesiz) ya da alınmış (mavi, tikli). kit.gloss(..., row = true).
function DesignKit.setClaim(button: TextButton, claimed: boolean)
	DesignKit.setGloss(button, if claimed then "Blue" else "Green")
	local glyph = button:FindFirstChild("IconImage", true)
	if glyph and glyph:IsA("ImageLabel") then
		glyph.Visible = claimed
	end
	button:SetAttribute("Blocked", claimed)
end

-- Üzerine gelince hafif büyür, basınca küçülür. Düğmenin AnchorPoint'i ortada olmalı.
function DesignKit.hover(button: GuiButton)
	local scale = make("UIScale", { Name = "HoverScale" }, button) :: UIScale
	local function to(value: number)
		TweenService:Create(scale, HOVER, { Scale = value }):Play()
	end
	button.MouseEnter:Connect(function()
		to(HOVER_SCALE)
	end)
	button.MouseLeave:Connect(function()
		to(1)
	end)
	button.InputBegan:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			to(PRESS_SCALE)
		end
	end)
	button.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			to(HOVER_SCALE)
		elseif input.UserInputType == Enum.UserInputType.Touch then
			to(1)
		end
	end)
end

export type Kit = {
	group: (root: Instance, name: string, side: Side, w: number, h: number, pc: Place?, phone: Place?) -> Frame,
	text: (parent: Instance, name: string, x: number, y: number, size: number, options: TextOptions?) -> TextLabel,
	stroke: (label: TextLabel, size: number, color: Color3?) -> (),
	button: (
		parent: Instance,
		name: string,
		key: string,
		x: number,
		y: number,
		w: number,
		h: number,
		pad: number? -- görselin dışına taşan dokunma payı (telefonda küçük kalan düğmeler)
	) -> TextButton,
	mirror: (button: TextButton, label: TextLabel) -> (),
	push: (
		parent: Instance,
		name: string,
		color: string,
		x: number,
		y: number,
		w: number,
		h: number,
		size: number,
		options: PushOptions?
	) -> TextButton,
	gloss: (
		parent: Instance,
		name: string,
		color: string,
		x: number,
		y: number,
		w: number,
		h: number,
		size: number,
		icon: string?,
		row: boolean? -- ikon ve yazı yan yana ortalanır (kısa yazılar: fiyat)
	) -> TextButton,
	soft: (
		parent: Instance,
		name: string,
		color: string,
		x: number,
		y: number,
		w: number,
		h: number,
		size: number,
		options: SoftOptions?
	) -> TextButton,
	sparkle: (parent: Instance, x: number, y: number, size: number) -> ImageLabel,
	meter: (
		parent: Instance,
		name: string,
		color: string,
		x: number,
		y: number,
		w: number,
		h: number,
		size: number
	) -> Bar,
	tag: (
		parent: Instance,
		name: string,
		color: string,
		x: number,
		y: number,
		w: number,
		h: number,
		size: number
	) -> (Frame, TextLabel),
	tile: (
		parent: Instance,
		name: string,
		color: string,
		x: number,
		y: number,
		w: number,
		h: number,
		radius: number?
	) -> Tile,
	slate: (parent: Instance, name: string, x: number, y: number, w: number, h: number, radius: number) -> Frame,
	screen: (screen: ScreenGui, name: string) -> Screen,
	tab: (screen: Screen, name: string, active: boolean) -> (TextButton, TextLabel),
	coin: (screen: Screen, name: string, icon: string) -> TextLabel,
	well: (parent: Instance, name: string, x: number, y: number, w: number, h: number, radius: number) -> Frame,
	border: (target: GuiObject, color: Color3, thickness: number, radius: number?) -> UIStroke,
	select: (parent: Instance, w: number, h: number) -> Frame,
	bar: (
		parent: Instance,
		name: string,
		x: number,
		y: number,
		w: number,
		h: number,
		color: string,
		fillName: string?
	) -> Bar,
	money: (parent: Instance, name: string, x: number, y: number, icon: string) -> TextLabel,
	window: (screen: ScreenGui, name: string, w: number, h: number, icon: string?) -> Window,
	layout: (screen: ScreenGui) -> Layout?,
	follow: (screen: ScreenGui, callback: ((Layout) -> ())?) -> (),
}

-- Üst yarısı açık, alt yarısı koyu.
local function barColor(top: Color3, bottom: Color3): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, top),
		ColorSequenceKeypoint.new(0.45, top),
		ColorSequenceKeypoint.new(0.46, bottom),
		ColorSequenceKeypoint.new(1, bottom),
	})
end
local BAR_COLORS: { [string]: ColorSequence } = {
	Red = barColor(Color3.fromRGB(255, 122, 126), Color3.fromRGB(242, 52, 84)),
	Blue = barColor(Color3.fromRGB(122, 224, 255), Color3.fromRGB(46, 170, 240)),
	Green = barColor(Color3.fromRGB(155, 240, 106), Color3.fromRGB(56, 190, 74)),
	Gold = barColor(Color3.fromRGB(255, 236, 122), Color3.fromRGB(255, 186, 40)),
}

function DesignKit.setBarColor(fill: GuiObject, color: string)
	local gradient = fill:FindFirstChildOfClass("UIGradient")
	if gradient then
		gradient.Color = BAR_COLORS[color]
	end
end

-- Parlak düğmenin renkleri: üst yarı, alt yarı, alt kenar, çizgi.
local GLOSS: { [string]: { Color3 } } = {
	Blue = {
		Color3.fromRGB(111, 210, 255),
		Color3.fromRGB(46, 141, 248),
		Color3.fromRGB(26, 95, 200),
		Color3.fromRGB(10, 47, 120),
	},
	Purple = {
		Color3.fromRGB(209, 139, 255),
		Color3.fromRGB(154, 69, 245),
		Color3.fromRGB(106, 36, 196),
		Color3.fromRGB(47, 10, 114),
	},
	Red = {
		Color3.fromRGB(255, 138, 150),
		Color3.fromRGB(245, 58, 86),
		Color3.fromRGB(184, 24, 56),
		Color3.fromRGB(92, 7, 32),
	},
	Green = {
		Color3.fromRGB(156, 245, 110),
		Color3.fromRGB(58, 200, 74),
		Color3.fromRGB(28, 142, 52),
		Color3.fromRGB(6, 74, 36),
	},
	Indigo = {
		Color3.fromRGB(118, 156, 255),
		Color3.fromRGB(63, 104, 238),
		Color3.fromRGB(44, 73, 189),
		Color3.fromRGB(19, 27, 102),
	},
	Grey = {
		Color3.fromRGB(163, 171, 201),
		Color3.fromRGB(132, 140, 173),
		Color3.fromRGB(102, 110, 144),
		Color3.fromRGB(32, 38, 74),
	},
	Gold = {
		Color3.fromRGB(255, 232, 112),
		Color3.fromRGB(255, 174, 38),
		Color3.fromRGB(214, 118, 8),
		Color3.fromRGB(122, 58, 0),
	},
}
function DesignKit.setGloss(button: GuiObject, color: string)
	local tone = GLOSS[color]
	local lip = button:FindFirstChild("LipFrame") :: Frame
	local face = button:FindFirstChild("FaceFrame") :: Frame
	local label = button:FindFirstChild("TitleLabel", true) :: TextLabel
	lip.BackgroundColor3 = tone[3]
	for _, owner in { lip, label } :: { GuiObject } do
		local stroke = owner:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color = tone[4]
		end
	end
	local gradient = face:FindFirstChildOfClass("UIGradient")
	if gradient then
		gradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, tone[1]),
			ColorSequenceKeypoint.new(0.5, tone[1]),
			ColorSequenceKeypoint.new(0.51, tone[2]),
			ColorSequenceKeypoint.new(1, tone[2]),
		})
	end
end

function DesignKit.setTile(tile: Tile, color: string)
	local tone = DesignKit.TILE_COLORS[color] or DesignKit.TILE_COLORS.Grey
	tile.Fill.Color = ColorSequence.new(tone.Top, tone.Bottom)
	tile.Dots.ImageColor3 = tone.Ink
	tile.Outline.Color = tone.Ink
end

function DesignKit.setTag(tag: Frame, color: string)
	local tone = DesignKit.TILE_COLORS[color] or DesignKit.TILE_COLORS.Grey
	local gradient, stroke = tag:FindFirstChildOfClass("UIGradient"), tag:FindFirstChildOfClass("UIStroke")
	if gradient and stroke then
		gradient.Color = ColorSequence.new(tone.Top, tone.Bottom)
		stroke.Color = tone.Ink
	end
	local label = tag:FindFirstChild("TagLabel")
	if label and label:IsA("TextLabel") then
		label.TextColor3 = if color == "Gold" or color == "Legendary" then tone.Ink else Color3.new(1, 1, 1)
	end
end

-- Yumuşak geçişli düğme ve kutular: üst, alt, alt kenar.
local SOFT: { [string]: { Color3 } } = {
	Green = { Color3.fromRGB(95, 220, 134), Color3.fromRGB(36, 168, 90), Color3.fromRGB(20, 112, 60) },
	Blue = { Color3.fromRGB(92, 196, 255), Color3.fromRGB(38, 118, 240), Color3.fromRGB(22, 74, 168) },
	Purple = { Color3.fromRGB(190, 128, 255), Color3.fromRGB(116, 58, 232), Color3.fromRGB(70, 28, 158) },
	Red = { Color3.fromRGB(255, 122, 138), Color3.fromRGB(224, 52, 82), Color3.fromRGB(152, 24, 50) },
	Gold = { Color3.fromRGB(255, 212, 94), Color3.fromRGB(242, 154, 28), Color3.fromRGB(168, 92, 8) },
	Grey = { Color3.fromRGB(150, 158, 186), Color3.fromRGB(98, 106, 138), Color3.fromRGB(58, 64, 90) },
}
function DesignKit.setSoft(button: GuiObject, color: string)
	local tone = SOFT[color]
	local lip = button:FindFirstChild("LipFrame") :: Frame
	local face = button:FindFirstChild("FaceFrame") :: Frame
	lip.BackgroundColor3 = tone[3]
	local gradient = face:FindFirstChildOfClass("UIGradient")
	if gradient then
		gradient.Color = ColorSequence.new(tone[1], tone[2])
	end
end

function DesignKit.setTab(button: GuiObject, active: boolean)
	local label = button:FindFirstChild("TitleLabel") :: TextLabel
	local line = button:FindFirstChild("LineFrame") :: Frame
	label.TextTransparency = if active then 0 else 0.45
	line.Visible = active
end

-- Basılamayan düğme solar (kit.gloss ve kit.soft).
function DesignKit.setEnabled(button: GuiButton, enabled: boolean)
	button:SetAttribute("Blocked", not enabled)
	local fade = if enabled then 0 else 0.5
	for _, object in button:GetDescendants() do
		if object:IsA("TextLabel") then
			object.TextTransparency = fade * 0.8
		elseif object:IsA("ImageLabel") and object.Name ~= "GridImage" then
			object.ImageTransparency = fade
		elseif object:IsA("Frame") and (object.Name == "FaceFrame" or object.Name == "LipFrame") then
			object.BackgroundTransparency = fade
		elseif object:IsA("UIStroke") then
			object.Transparency = fade
		end
	end
end

-- Açık çerçevesiz ekran varken oyun bulanık durur.
local blur: BlurEffect? = nil
local blurred: { [Instance]: boolean } = {}
function DesignKit.setBlur(owner: Instance, on: boolean)
	blurred[owner] = if on then true else nil
	if blur == nil then
		blur = make("BlurEffect", { Name = "ScreenBlur", Size = 18, Enabled = false }, Lighting)
	end
	(blur :: BlurEffect).Enabled = next(blurred) ~= nil
end

-- Çubuğun doluluğu (0..1).
function DesignKit.setBar(bar: Bar, ratio: number)
	bar.Fill.Size = UDim2.fromScale(math.clamp(ratio, 0, 1), 1)
end

local HEADER_X, HEADER_Y = 90, 56 -- başlığın yeri
local BACKDROP_REACH = 200 -- karartma üst çubuğun ve kenarların altına kadar uzanır (piksel)

-- Bir ekranın grupları ve yazıları. Her ScreenGui kendi kit'ini kullanır. phoneText: telefonda yazılar
-- (kendi Phone boyu verilmeyenler) bu kadar kat büyür.
function DesignKit.new(phoneText: number?): Kit
	local phoneFactor = phoneText or 1
	local phoneNow = false
	local groups: { Group } = {}
	local texts: { { Label: TextLabel, Size: number, Phone: number, Lines: number, Group: Group?, Tight: boolean } } =
		{}
	local strokes: { { Stroke: UIStroke, Size: number, Group: Group? } } = {}
	local fit = 1
	local headers: { { Header: Frame, Panel: Frame } } = {}

	local function groupOf(object: Instance): Group?
		for _, group in groups do
			if object:IsDescendantOf(group.Frame) then
				return group
			end
		end
		return nil
	end

	-- UIScale yazı kenarını küçültmez: kalınlık grubun ölçeğine göre yazılır.
	local function thickness(size: number, group: Group?): number
		return math.max(size * STROKE * (if group then group.Scale.Scale else fit), 1)
	end

	local kit = {}

	function kit.stroke(label: TextLabel, size: number, color: Color3?)
		local owner = groupOf(label)
		local stroke = make("UIStroke", {
			Color = color or INK,
			LineJoinMode = Enum.LineJoinMode.Round,
			Thickness = thickness(size, owner),
		}, label) :: UIStroke
		table.insert(strokes, { Stroke = stroke, Size = size, Group = owner })
	end

	-- x: hizaya göre sol, orta ya da sağ; y: satırın ortası. Yazı satıra ve Width'e sığacak kadar küçülür.
	function kit.text(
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
			Size = UDim2.fromOffset(
				if o.Flow then 0 else o.Width or 400,
				(if phoneNow then o.Phone or size * phoneFactor else size) * LINE * (o.Lines or 1)
			),
			TextXAlignment = if align == "Left"
				then Enum.TextXAlignment.Left
				elseif align == "Right" then Enum.TextXAlignment.Right
				else Enum.TextXAlignment.Center,
			FontFace = if o.Plain then BOLD else HEAVY,
			AutomaticSize = if o.Flow then Enum.AutomaticSize.X else nil,
			TextColor3 = o.Color or Color3.new(1, 1, 1),
			TextScaled = o.Lines == nil and not o.Flow,
			TextWrapped = if o.Lines then true else nil, -- false yazmak TextScaled'ı da kapatır
			TextSize = if phoneNow then o.Phone or size * phoneFactor else size,
			Text = "",
			ZIndex = 3,
		}, parent) :: TextLabel
		table.insert(texts, {
			Label = object,
			Size = size,
			Phone = o.Phone or size * phoneFactor,
			Lines = o.Lines or 1,
			Group = groupOf(object),
			Tight = o.Tight == true,
		})
		if not o.Plain and not o.Clean then
			kit.stroke(object, size, o.Ink)
		end
		return object
	end

	-- Düğmenin kendi yazısı görünmez; tasarımdaki kenarlı yazı onu izler (kod düğmenin Text'ini yazar).
	function kit.mirror(button: TextButton, label: TextLabel)
		button.TextTransparency = 1
		label.Text = button.Text
		button:GetPropertyChangedSignal("Text"):Connect(function()
			label.Text = button.Text
		end)
	end

	function kit.button(
		parent: Instance,
		name: string,
		key: string,
		x: number,
		y: number,
		w: number,
		h: number,
		pad: number?
	): TextButton
		local extra = pad or 0
		local object = make("TextButton", {
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(x + w / 2, y + h / 2),
			Size = UDim2.fromOffset(w + extra * 2, h + extra * 2),
			Text = "",
			TextTransparency = 1,
		}, parent) :: TextButton
		if extra > 0 then
			-- İçerik görselin sol üst köşesinden ölçülmeye devam etsin.
			make("UIPadding", {
				PaddingTop = UDim.new(0, extra),
				PaddingBottom = UDim.new(0, extra),
				PaddingLeft = UDim.new(0, extra),
				PaddingRight = UDim.new(0, extra),
			}, object)
		end
		DesignKit.image(object, key, 0, 0, w, h).Name = "Card"
		DesignKit.hover(object)
		return object
	end

	function kit.group(root: Instance, name: string, side: Side, w: number, h: number, pc: Place?, phone: Place?): Frame
		local object = DesignKit.frame(root, name, 0, 0, w, h)
		local scale = make("UIScale", {}, object) :: UIScale
		table.insert(groups, { Frame = object, Scale = scale, Side = side, Pc = pc, Phone = phone })
		return object
	end

	-- Çerçeve kenarı: UIScale kalınlığı küçültmediği için yazı kenarlarıyla birlikte ölçeklenir.
	function kit.border(target: GuiObject, color: Color3, width: number, radius: number?): UIStroke
		if radius then
			make("UICorner", { CornerRadius = UDim.new(0, radius) }, target)
		end
		local owner = groupOf(target)
		local size = width / STROKE
		local stroke = make("UIStroke", {
			Color = color,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			LineJoinMode = Enum.LineJoinMode.Round,
			Thickness = thickness(size, owner),
		}, target) :: UIStroke
		table.insert(strokes, { Stroke = stroke, Size = size, Group = owner })
		return stroke
	end

	-- Seçili kartın beyaz çerçevesi (başta gizli).
	function kit.select(parent: Instance, w: number, h: number): Frame
		local object = DesignKit.frame(parent, "SelectFrame", 0, 0, w, h)
		object.ZIndex = 4
		object.Visible = false
		kit.border(object, Color3.new(1, 1, 1), 5, 16)
		return object
	end

	function kit.bar(
		parent: Instance,
		name: string,
		x: number,
		y: number,
		w: number,
		h: number,
		color: string,
		fillName: string?
	): Bar
		local track = DesignKit.frame(parent, name, x, y, w, h)
		track.BackgroundColor3 = Color3.fromRGB(30, 14, 66)
		track.BackgroundTransparency = 0.12
		kit.border(track, INK, 4, h * 0.3)
		local function layer(layerName: string): Frame
			local object = make("Frame", {
				Name = layerName,
				BackgroundColor3 = Color3.new(1, 1, 1),
				BorderSizePixel = 0,
				Size = UDim2.fromScale(0, 1),
			}, track) :: Frame
			make("UICorner", { CornerRadius = UDim.new(0, h * 0.28) }, object)
			return object
		end
		-- Azalınca arkada kısa süre beyaz iz kalır.
		local trail = layer("TrailFrame")
		trail.BackgroundTransparency = 0.25
		local fill = layer(fillName or "FillFrame")
		make("UIGradient", { Color = BAR_COLORS[color], Rotation = 90 }, fill)
		fill:GetPropertyChangedSignal("Size"):Connect(function()
			if fill.Size.X.Scale >= trail.Size.X.Scale then
				trail.Size = fill.Size
			else
				TweenService:Create(trail, TRAIL, { Size = fill.Size }):Play()
			end
		end)
		local label = kit.text(track, "BarLabel", w / 2, h / 2, h * 0.56, { Width = w - 20 })
		return { Frame = track, Fill = fill, Label = label }
	end

	-- Çerçevesiz ekranların iki tonlu parlak düğmesi (görselsiz). Yazısı düğmenin Text'inden gelir; rengi
	-- DesignKit.setGloss(düğme, renk).
	function kit.gloss(
		parent: Instance,
		name: string,
		color: string,
		x: number,
		y: number,
		w: number,
		h: number,
		size: number,
		icon: string?,
		row: boolean?
	): TextButton
		local radius = h * 0.28
		local object = make("TextButton", {
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(x + w / 2, y + h / 2),
			Size = UDim2.fromOffset(w, h),
			Text = "",
			TextTransparency = 1,
		}, parent) :: TextButton
		local shadow = DesignKit.frame(object, "ShadowFrame", -4, 10, w + 8, h + 8)
		shadow.BackgroundColor3 = Color3.fromRGB(8, 4, 22)
		shadow.BackgroundTransparency = 0.6
		shadow.ZIndex = 0
		make("UICorner", { CornerRadius = UDim.new(0, radius + 4) }, shadow)
		local lip = DesignKit.frame(object, "LipFrame", 0, 0, w, h)
		lip.BackgroundTransparency = 0
		kit.border(lip, INK, 5, radius)
		local face = DesignKit.frame(object, "FaceFrame", 0, 0, w, h - 8)
		face.BackgroundColor3 = Color3.new(1, 1, 1)
		face.BackgroundTransparency = 0
		make("UICorner", { CornerRadius = UDim.new(0, radius) }, face)
		make("UIGradient", { Rotation = 90 }, face)
		local edge = DesignKit.frame(face, "EdgeFrame", radius * 0.7, 3, w - radius * 1.4, 4)
		edge.BackgroundColor3 = Color3.new(1, 1, 1)
		edge.BackgroundTransparency = 0.4
		make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, edge)
		if row then
			local content = DesignKit.frame(object, "ContentFrame", 0, -4, w, h)
			make("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 9),
			}, content)
			local glyph = DesignKit.image(content, icon or "ui_fx_none", 0, 0, h * 0.58)
			glyph.Name = "IconImage"
			glyph.BackgroundTransparency = 1
			glyph.ScaleType = Enum.ScaleType.Fit
			local title = kit.text(content, "TitleLabel", 0, 0, size, { Flow = true })
			title.LayoutOrder = 2
			kit.mirror(object, title)
			DesignKit.setGloss(object, color)
			DesignKit.hover(object)
			return object
		end
		local middle, width = w / 2, w - 24
		if icon then
			local glyph = DesignKit.image(object, icon, h * 0.2, h * 0.08, h * 0.72)
			glyph.Name = "IconImage"
			glyph.BackgroundTransparency = 1
			middle, width = (w + h * 0.74) / 2, w - h * 1.15
		end
		kit.mirror(object, kit.text(object, "TitleLabel", middle, h / 2 - 4, size, { Width = width }))
		DesignKit.setGloss(object, color)
		DesignKit.hover(object)
		return object
	end

	-- Koyu, yarı saydam, yuvarlak köşeli kutu (çerçevesiz ekranlar).
	function kit.slate(
		parent: Instance,
		name: string,
		x: number,
		y: number,
		w: number,
		h: number,
		radius: number
	): Frame
		local object = DesignKit.frame(parent, name, x, y, w, h)
		object.BackgroundColor3 = DesignKit.SLATE
		object.BackgroundTransparency = 0.35
		make("UICorner", { CornerRadius = UDim.new(0, radius) }, object)
		return object
	end

	-- Yumuşak geçişli, altıgen desenli düğme. Yazısı düğmenin Text'inden gelir; rengi DesignKit.setSoft.
	function kit.soft(
		parent: Instance,
		name: string,
		color: string,
		x: number,
		y: number,
		w: number,
		h: number,
		size: number,
		options: SoftOptions?
	): TextButton
		local o: SoftOptions = options or {}
		local radius = 24
		local object = make("TextButton", {
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(x + w / 2, y + h / 2),
			Size = UDim2.fromOffset(w, h),
			Text = "",
			TextTransparency = 1,
		}, parent) :: TextButton
		local lip = DesignKit.frame(object, "LipFrame", 0, 6, w, h - 2)
		lip.BackgroundTransparency = 0
		make("UICorner", { CornerRadius = UDim.new(0, radius) }, lip)
		local face = DesignKit.frame(object, "FaceFrame", 0, 0, w, h - 4)
		face.BackgroundColor3 = Color3.new(1, 1, 1)
		face.BackgroundTransparency = 0
		make("UICorner", { CornerRadius = UDim.new(0, radius) }, face)
		make("UIGradient", { Rotation = 90 }, face)
		local grid = DesignKit.image(object, "ui_fx_hexgrid", 0, 0, w, h - 4)
		grid.Name = "GridImage"
		grid.ScaleType = Enum.ScaleType.Crop
		grid.ImageTransparency = 0.76
		make("UICorner", { CornerRadius = UDim.new(0, radius) }, grid)
		local inner = DesignKit.frame(object, "EdgeFrame", 3, 3, w - 6, h - 10)
		kit.border(inner, Color3.new(1, 1, 1), 3, radius - 3).Transparency = 0.72
		local function row(rowName: string, x0: number, side: Enum.HorizontalAlignment, gap: number): Frame
			local holder = DesignKit.frame(object, rowName, x0, -2, w - 18 - x0, h)
			make("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = side,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, gap),
			}, holder)
			return holder
		end
		local content = row(
			"ContentFrame",
			18,
			if o.Price then Enum.HorizontalAlignment.Left else Enum.HorizontalAlignment.Center,
			12
		)
		if o.Icon then
			local glyph = DesignKit.image(content, o.Icon, 0, 0, o.IconSize or 36)
			glyph.Name = "IconImage"
			glyph.BackgroundTransparency = 1
			glyph.ScaleType = Enum.ScaleType.Fit
		end
		local title = kit.text(
			content,
			"TitleLabel",
			0,
			0,
			size,
			{ Flow = true, Clean = true, Phone = if o.Price and w < 300 then size else nil }
		)
		title.LayoutOrder = 2
		kit.mirror(object, title)
		if o.Price then
			local holder = row("PriceFrame", 18, Enum.HorizontalAlignment.Right, 6)
			DesignKit.image(holder, "ui_i_gold", 0, 0, 30).LayoutOrder = 1
			kit.text(holder, "PriceLabel", 0, 0, 24, { Flow = true, Clean = true }).LayoutOrder = 2
		end
		DesignKit.setSoft(object, color)
		DesignKit.hover(object)
		return object
	end

	-- Renkli kart (DesignKit.TILE_COLORS). Rengi DesignKit.setTile.
	function kit.tile(
		parent: Instance,
		name: string,
		color: string,
		x: number,
		y: number,
		w: number,
		h: number,
		radius: number?
	): Tile
		local round = radius or 26
		local object = DesignKit.frame(parent, name, x, y, w, h)
		local shadow = DesignKit.frame(object, "ShadowFrame", -5, 8, w + 10, h + 10)
		shadow.BackgroundColor3 = Color3.fromRGB(8, 4, 22)
		shadow.BackgroundTransparency = 0.5
		shadow.ZIndex = 0
		make("UICorner", { CornerRadius = UDim.new(0, round + 5) }, shadow)
		local face = DesignKit.frame(object, "FaceFrame", 0, 0, w, h)
		face.BackgroundColor3 = Color3.new(1, 1, 1)
		face.BackgroundTransparency = 0
		local outline = kit.border(face, INK, 5, round)
		local fill = make("UIGradient", { Rotation = 90 }, face) :: UIGradient
		local function layer(key: string, transparency: number, y0: number): ImageLabel
			local item = DesignKit.image(object, key, 0, y0, w, h - y0)
			item.ScaleType = Enum.ScaleType.Crop
			item.ImageTransparency = transparency
			make("UICorner", { CornerRadius = UDim.new(0, round) }, item)
			return item
		end
		local rays = layer("ui_fx_burst_soft", 0.76, 0)
		local dots = layer("ui_fx_dots", 0.8, h * 0.35)
		local edge = DesignKit.frame(object, "EdgeFrame", 5, 5, w - 10, h - 10)
		kit.border(edge, Color3.new(1, 1, 1), 5, round - 5).Transparency = 0.62
		local shade = DesignKit.frame(object, "ShadeFrame", -5, -5, w + 10, h + 10)
		shade.BackgroundColor3 = DesignKit.SLATE
		shade.BackgroundTransparency = 0.4
		shade.Visible = false
		shade.ZIndex = 6
		make("UICorner", { CornerRadius = UDim.new(0, round + 5) }, shade)
		local tile: Tile = {
			Frame = object,
			Face = face,
			Fill = fill,
			Rays = rays,
			Dots = dots,
			Edge = edge,
			Outline = outline,
			Shade = shade,
		}
		DesignKit.setTile(tile, color)
		return tile
	end

	-- Dört köşeli beyaz pırıltı.
	function kit.sparkle(parent: Instance, x: number, y: number, size: number): ImageLabel
		local star = DesignKit.image(parent, "ui_fx_spark", x - size / 2, y - size / 2, size)
		star.ImageTransparency = 0.25
		return star
	end

	-- Renkli kartın içindeki ilerleme çubuğu: kartın koyu renginde yol, sarı dolgu (DesignKit.setBar).
	function kit.meter(
		parent: Instance,
		name: string,
		color: string,
		x: number,
		y: number,
		w: number,
		h: number,
		size: number
	): Bar
		local tone = DesignKit.TILE_COLORS[color]
		local track = DesignKit.frame(parent, name, x, y, w, h)
		track.BackgroundColor3 = tone.Ink
		track.BackgroundTransparency = 0
		make("UICorner", { CornerRadius = UDim.new(0, h * 0.3) }, track)
		local room = DesignKit.frame(track, "RoomFrame", 4, 4, w - 8, h - 8)
		local fill = make("Frame", {
			Name = "FillFrame",
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
			Size = UDim2.fromScale(0, 1),
		}, room) :: Frame
		make("UICorner", { CornerRadius = UDim.new(0, h * 0.24) }, fill)
		local top, bottom = Color3.fromRGB(255, 240, 122), Color3.fromRGB(255, 194, 31)
		make("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, top),
				ColorSequenceKeypoint.new(0.5, top),
				ColorSequenceKeypoint.new(0.51, bottom),
				ColorSequenceKeypoint.new(1, bottom),
			}),
		}, fill)
		local label = kit.text(track, "BarLabel", w / 2, h / 2, size, { Width = w - 20, Ink = tone.Ink })
		return { Frame = track, Fill = fill, Label = label }
	end

	-- Küçük renkli etiket ("PAKET", "YENİ", sayı rozeti). Rengi DesignKit.setTag.
	function kit.tag(
		parent: Instance,
		name: string,
		color: string,
		x: number,
		y: number,
		w: number,
		h: number,
		size: number
	): (Frame, TextLabel)
		local object = DesignKit.frame(parent, name, x, y, w, h)
		object.BackgroundColor3 = Color3.new(1, 1, 1)
		object.BackgroundTransparency = 0
		object.ZIndex = 5
		kit.border(object, INK, 4, h * 0.3)
		make("UIGradient", { Rotation = 90 }, object)
		local label = kit.text(object, "TagLabel", w / 2, h / 2, size, { Width = w - 12, Clean = true })
		DesignKit.setTag(object, color)
		return object, label
	end

	-- Başlık Roblox'un sol üstteki kendi düğmelerinin altına girmesin.
	local function placeHeaders()
		local scale = ((if phoneNow then PHONE.Y else PC.Y) / PC.Y) * fit
		for _, item in headers do
			local left = 0
			if item.Header.Position.Y.Offset * scale < GuiService.TopbarInset.Max.Y then
				left = (GuiService.TopbarInset.Min.X + 12 - item.Panel.Position.X.Offset) / scale
			end
			item.Header.Position = UDim2.fromOffset(math.max(HEADER_X, left), item.Header.Position.Y.Offset)
		end
	end

	-- Çerçevesiz lobi ekranı.
	function kit.screen(screen: ScreenGui, name: string): Screen
		screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		local root = make("Frame", {
			Name = name,
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			Visible = false,
			ZIndex = 10,
		}, screen) :: Frame
		local backdrop = make("Frame", {
			Name = "Backdrop",
			Active = true, -- arkadaki oyuna tıklanmasın
			BackgroundColor3 = DesignKit.BACKDROP,
			BackgroundTransparency = 0.42,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(-BACKDROP_REACH, -BACKDROP_REACH),
			Size = UDim2.new(1, BACKDROP_REACH * 2, 1, BACKDROP_REACH * 2),
		}, root) :: Frame
		make("ImageLabel", {
			Name = "GlowImage",
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Image = IMAGES.ui_fx_glow,
			ImageColor3 = Color3.fromRGB(130, 80, 255),
			ImageTransparency = 0.62,
			Position = UDim2.fromScale(0.5, 0.45),
			Size = UDim2.fromScale(1.1, 1.4),
		}, root)
		local small = PHONE.Y / PC.Y
		local panel = kit.group(
			root,
			"ScreenFrame",
			"Center",
			PC.X,
			PC.Y,
			DesignKit.at(0, 0, 1),
			DesignKit.at((PHONE.X - PC.X * small) / 2, 0, small)
		)
		local header = DesignKit.frame(panel, "HeaderFrame", HEADER_X, HEADER_Y, 1200, 68)
		header.ZIndex = 5
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 48),
		}, header)
		local title = kit.text(header, "TitleLabel", 0, 0, 50, { Flow = true, Clean = true })
		local close = make("TextButton", {
			Name = "CloseButton",
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0.86,
			Position = UDim2.fromOffset(PC.X - 122, 90),
			Size = UDim2.fromOffset(64, 64),
			Text = "",
			ZIndex = 8,
		}, panel) :: TextButton
		make("UICorner", { CornerRadius = UDim.new(0, 20) }, close)
		DesignKit.image(close, "ui_g_close", 18, 18, 28).BackgroundTransparency = 1
		DesignKit.hover(close)
		local money = DesignKit.frame(panel, "MoneyFrame", PC.X - 190, 60, 600, 60)
		money.AnchorPoint = Vector2.new(1, 0)
		money.ZIndex = 5
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 10),
		}, money)
		table.insert(headers, { Header = header, Panel = panel })
		-- Roblox düğmelerinin yeri ekran kurulduktan sonra belli olabilir: sadece başlık kayar.
		GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(placeHeaders)
		root:GetPropertyChangedSignal("Visible"):Connect(function()
			DesignKit.setBlur(root, root.Visible)
			if root.Visible then
				backdrop.BackgroundTransparency = 1
				TweenService:Create(backdrop, FADE, { BackgroundTransparency = 0.42 }):Play()
			end
		end)
		return { Root = root, Panel = panel, Header = header, Title = title, Money = money, Close = close }
	end

	-- Başlığın yanındaki sekme; seçili olanın altı sarı çizgili (DesignKit.setTab).
	function kit.tab(screen: Screen, name: string, active: boolean): (TextButton, TextLabel)
		local button = make("TextButton", {
			Name = name,
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1,
			LayoutOrder = #screen.Header:GetChildren(),
			Size = UDim2.fromOffset(0, 60),
			Text = "",
		}, screen.Header) :: TextButton
		local label = kit.text(button, "TitleLabel", 0, 32, 27, { Flow = true, Clean = true, Align = "Left" })
		local line = make("Frame", {
			Name = "LineFrame",
			BackgroundColor3 = DesignKit.ACTIVE,
			BorderSizePixel = 0,
			Position = UDim2.new(0, 0, 1, -4),
			Size = UDim2.new(1, 0, 0, 6),
		}, button) :: Frame
		make("UICorner", { CornerRadius = UDim.new(0, 3) }, line)
		DesignKit.setTab(button, active)
		return button, label
	end

	-- Sağ üstteki para göstergesi; dönen yazıya miktar yazılır. İlk eklenen en sağdadır.
	function kit.coin(screen: Screen, name: string, icon: string): TextLabel
		local order = -2 * #screen.Money:GetChildren()
		local label = kit.text(screen.Money, name .. "Label", 0, 0, 28, { Flow = true, Clean = true })
		label.LayoutOrder = order + 1
		DesignKit.image(screen.Money, icon, 0, 0, 44).LayoutOrder = order
		make(
			"Frame",
			{ Name = "GapFrame", BackgroundTransparency = 1, Size = UDim2.fromOffset(18, 1), LayoutOrder = order - 1 },
			screen.Money
		)
		return label
	end

	-- Ekran boyutu değişince çağrılır. nil: ekranın boyu henüz belli değil.
	function kit.layout(screen: ScreenGui): Layout?
		-- Üst çubuk payı olan ekranda tasarımın y'si gerçek ekranın tepesinden sayılır.
		local inset = if screen.IgnoreGuiInset then 0 else GuiService:GetGuiInset().Y
		local area = screen.AbsoluteSize + Vector2.new(0, inset)
		if screen.AbsoluteSize.X <= 0 or screen.AbsoluteSize.Y <= 0 then
			return nil
		end
		local isPhone = area.Y <= PHONE_MAX_HEIGHT
		local base = if isPhone then PHONE else PC
		fit = math.min(area.X / base.X, area.Y / base.Y)
		phoneNow = isPhone
		local top = (area.Y - base.Y * fit) / 2 - inset
		for _, item in groups do
			local place = if isPhone then item.Phone else item.Pc
			item.Frame.Visible = place ~= nil
			if place == nil then
				continue
			end
			local x = if item.Side == "Left"
				then place.X * fit
				elseif item.Side == "Right" then area.X - (base.X - place.X) * fit
				else area.X / 2 + (place.X - base.X / 2) * fit
			-- Telefonda sol üstte Roblox'un kendi düğmeleri var: sekmeler onların sağından başlar.
			if isPhone and item.Frame.Name == "TabsFrame" then
				x = math.max(x, GuiService.TopbarInset.Min.X + 6)
			end
			item.Scale.Scale = place.Scale * fit
			item.Frame.Position = UDim2.fromOffset(math.round(x), math.round(top + place.Y * fit))
		end
		placeHeaders()
		for _, item in texts do
			local size = item.Size
			if isPhone and item.Tight then
				size = item.Phone
			elseif isPhone then
				local place = if item.Group then item.Group.Phone else nil
				size = math.max(item.Phone, PHONE_MIN_TEXT / (if place then place.Scale else 1))
			end
			item.Label.Size = UDim2.new(item.Label.Size.X, UDim.new(0, size * LINE * item.Lines))
			item.Label.TextSize = size
		end
		for _, item in strokes do
			item.Stroke.Thickness = thickness(item.Size, item.Group)
		end
		return { IsPhone = isPhone, Fit = fit, Area = area }
	end

	-- Ekran boyutu değiştikçe (ve ekran PlayerGui'ye konunca) yerleştirir.
	function kit.follow(screen: ScreenGui, callback: ((Layout) -> ())?)
		local function update()
			local result = kit.layout(screen)
			if result and callback then
				callback(result)
			end
		end
		screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)
		screen.AncestryChanged:Connect(function()
			task.defer(update)
		end)
		update()
	end

	return kit
end

return DesignKit
