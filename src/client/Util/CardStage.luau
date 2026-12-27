--!strict
-- Kart seçim ekranı (CardPickGui): parçaları kurar ve animasyonları oynatır. Kartlar alevli arka yüzleriyle aşağıdan
-- gelir, sırayla döner. Özel kart en son açılır: Efsanevi (karartma, ışık sütunu, titreme), evrim (eski silah titrer,
-- patlar, yenisi çıkar). Açılış sürerken ilk tıklama kart seçmez, kartları hemen açar (Skip).
-- Ne seçilebileceğine ve sunucuya ne gideceğine UIController karar verir. Evrim seçilince oynayan sahne: Util/EvolveScene.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local DesignKit = require(script.Parent.DesignKit)
local Motion = require(script.Parent.Motion)
local Sfx = require(script.Parent.Sfx)
local UiBuild = require(script.Parent.UiBuild)

local make = UiBuild.make
local at, frame, image = DesignKit.at, DesignKit.frame, DesignKit.image
local phase, lerp, back, keys = Motion.phase, Motion.lerp, Motion.back, Motion.keys

local COUNT = Config.Progression.CardOptions
local W, H = 370, 500 -- kart
local STEP = 430 -- kartların arası
local STAGE_W, STAGE_H = COUNT * STEP, 640
local CARD_Y = 350 -- kartın ortası (ikon kartın üstünden taşar)
local PIPS = Config.Progression.WeaponMaxLevel
local STARS = 110
local WHITE = Color3.new(1, 1, 1)
local DIM = Color3.fromRGB(38, 10, 84)
local DIM_TRANSPARENCY = 0.35
local BLUR = 14
local CLOSE_TIME = 0.32
local PIP_ON, PIP_NEW, PIP_OFF = Color3.fromRGB(255, 243, 107), Color3.fromRGB(125, 255, 90), Color3.fromRGB(34, 22, 70)
local BADGE_NEW = ColorSequence.new(Color3.fromRGB(141, 255, 94), Color3.fromRGB(79, 220, 55))
local BADGE_NEW_INK = Color3.fromRGB(12, 74, 23)
local BADGE_EVOLVE = ColorSequence.new(Color3.fromRGB(255, 240, 122), Color3.fromRGB(255, 181, 46))
local BADGE_EVOLVE_INK = Color3.fromRGB(122, 58, 0)
local STAR_COUNT: { [string]: number } = { Common = 0, Uncommon = 6, Rare = 10, Epic = 16, Legendary = 34, Mythic = 34 }

export type CardView = {
	Rarity: Types.Rarity,
	Evolve: boolean,
	Icon: string,
	OldIcon: string?, -- evrimde eski silah
	Name: string,
	Kind: string,
	Desc: string,
	Badge: string?, -- köşedeki şerit ("YENİ", "EVRİM")
	Pips: number?, -- silah seviyesi (sonuncusu yeni kazanılan)
}
type Pop = { Object: GuiObject, Scale: UIScale, Delay: number }
type Card = {
	Button: TextButton,
	BodyScale: UIScale,
	Shadow: Frame,
	Face: Frame,
	FaceGradient: UIGradient,
	FaceStroke: UIStroke,
	Shine: UIGradient,
	Back: ImageLabel,
	Leak: Frame,
	Glow: ImageLabel,
	Halo: ImageLabel,
	Ring: Frame,
	RingStroke: UIStroke,
	Icon: ImageLabel,
	OldIcon: ImageLabel,
	Flash: ImageLabel,
	Name: TextLabel,
	Kind: TextLabel,
	Desc: TextLabel,
	DescFrame: Frame,
	Pips: Frame,
	PipDots: { Frame },
	PipStrokes: { UIStroke },
	EvolveRow: Frame,
	RowOld: ImageLabel,
	RowNew: ImageLabel,
	Badge: Frame,
	BadgeScale: UIScale,
	BadgeLabel: TextLabel,
	BadgeGradient: UIGradient,
	BadgeStroke: UIStroke,
	Pops: { Pop },
	X: number,
	-- Bu teklifteki hali
	View: CardView?,
	Mode: "Normal" | "Legendary" | "Evolve",
	Flip: number, -- dönmeye başladığı an
	Reveal: number, -- içeriğin çıkmaya başladığı an
}

local CardStage = {}

local gui: ScreenGui
local root: Frame
local dim: Frame
local stage: Frame
local darkness: Frame
local rays: ImageLabel
local pillar: Frame
local pillarScale = 0
local titleLabel: TextLabel
local titleScale: UIScale
local subtitleLabel: TextLabel
local timerFill: Frame
local headerFrames: { Frame } = {}
local actionsFrame: Frame
local actionButtons: { [string]: TextButton } = {}
local actionCounts: { [string]: TextLabel } = {}
local blur: BlurEffect
local cards: { Card } = {}
local stars: { Motion.Star } = {}
local connection: RBXScriptConnection? = nil

local startedAt = 0
local introEnd = 0
local special: Card? = nil -- Efsanevi ya da evrim kartı
local titles = { "", "" } -- normal başlık, özel kart açılınca yazılan başlık
local titleAt = math.huge
local soundAt = math.huge
local chosen: number? = nil -- seçilen kart; 0: hiçbiri (Atla)
local chosenAt = 0
local closingAt: number? = nil

-- Kurulum ---------------------------------------------------------------------------------------

local function centered(object: GuiObject, x: number, y: number)
	object.AnchorPoint = Vector2.new(0.5, 0.5)
	object.Position = UDim2.fromOffset(x, y)
end

local function rounded(parent: Instance, name: string, radius: number, layer: number): Frame
	local object = frame(parent, name, W / 2, H / 2, W, H)
	object.AnchorPoint = Vector2.new(0.5, 0.5)
	object.BackgroundTransparency = 0
	object.BorderSizePixel = 0
	object.ZIndex = layer
	make("UICorner", { CornerRadius = UDim.new(0, radius) }, object)
	return object
end

local function buildCard(kit: DesignKit.Kit, index: number): Card
	local x = STAGE_W / 2 + (index - (COUNT + 1) / 2) * STEP
	local button = make("TextButton", {
		Name = `Card{index}Button`,
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(x, CARD_Y),
		Size = UDim2.fromOffset(W, H),
		Text = "",
		ZIndex = 2,
	}, stage) :: TextButton
	DesignKit.hover(button)
	local body = frame(button, "Body", W / 2, H / 2, W, H)
	body.AnchorPoint = Vector2.new(0.5, 0.5)
	local bodyScale = make("UIScale", {}, body) :: UIScale

	local glow = image(body, "ui_fx_glow", 0, 0, W * 2.1, H * 1.75)
	glow.Name = "GlowImage"
	centered(glow, W / 2, H / 2)
	glow.ZIndex = 0
	local ring = rounded(body, "RingFrame", 40, 0)
	ring.BackgroundTransparency = 1
	local ringStroke = kit.border(ring, WHITE, 14)
	local shadow = rounded(body, "ShadowFrame", 38, 0)
	shadow.BackgroundColor3 = Color3.fromRGB(8, 4, 22)
	shadow.BackgroundTransparency = 0.5
	shadow.Position = UDim2.fromOffset(W / 2, H / 2 + 20)

	local face = rounded(body, "FaceFrame", 34, 1)
	face.BackgroundColor3 = WHITE
	local faceGradient = make("UIGradient", { Rotation = 90 }, face) :: UIGradient
	local faceStroke = kit.border(face, DesignKit.INK, 7)
	local pattern = image(face, "ui_card_face", 0, 0, W, H)
	pattern.BackgroundTransparency = 1
	pattern.Size = UDim2.fromScale(1, 1)
	local shineFrame = make("Frame", {
		Name = "ShineFrame",
		BackgroundColor3 = WHITE,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 2,
	}, face) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 34) }, shineFrame)
	local shine = make("UIGradient", {
		Rotation = 18,
		Offset = Vector2.new(-1, 0),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.34, 1),
			NumberSequenceKeypoint.new(0.5, 0.25),
			NumberSequenceKeypoint.new(0.66, 1),
			NumberSequenceKeypoint.new(1, 1),
		}),
	}, shineFrame) :: UIGradient

	local content = frame(body, "ContentFrame", 0, 0, W, H)
	content.ZIndex = 2
	local halo = image(content, "ui_fx_flash", 0, 0, 340, 320)
	halo.Name = "HaloImage"
	centered(halo, W / 2, 90)
	local oldIcon = DesignKit.icon(content, 0, 0, 280)
	oldIcon.Name = "OldIconImage"
	centered(oldIcon, W / 2, 64)
	oldIcon.ZIndex = 3
	local icon = DesignKit.icon(content, 0, 0, 280)
	centered(icon, W / 2, 64)
	icon.ZIndex = 3
	local flash = image(content, "ui_fx_flash", 0, 0, 280)
	flash.Name = "FlashImage"
	centered(flash, W / 2, 64)
	flash.ZIndex = 5

	local name = kit.text(content, "NameLabel", W / 2, 228, 39, { Width = W - 24 })
	local kind = kit.text(content, "KindLabel", W / 2, 278, 23, { Width = W - 30, Color = DesignKit.YELLOW })
	local pips = frame(content, "PipsFrame", W / 2 - (PIPS * 34 - 10) / 2, 304, PIPS * 34 - 10, 24)
	local dots: { Frame }, dotStrokes: { UIStroke } = {}, {}
	for dot = 1, PIPS do
		local pip = frame(pips, "Pip", (dot - 1) * 34 + 12, 12, 24, 24)
		pip.AnchorPoint = Vector2.new(0.5, 0.5)
		pip.BackgroundTransparency = 0
		dots[dot], dotStrokes[dot] = pip, kit.border(pip, DesignKit.INK, 4, 12)
	end
	local row = frame(content, "EvolveRow", W / 2 - 80, 294, 160, 48)
	local rowOld = DesignKit.icon(row, 0, 0, 48)
	rowOld.Name = "RowOldImage"
	kit.text(row, "ArrowLabel", 80, 23, 34, { Width = 50, Color = PIP_ON }).Text = ">"
	local rowNew = DesignKit.icon(row, 112, 0, 48)
	rowNew.Name = "RowNewImage"
	local descFrame = frame(content, "DescFrame", 18, 346, W - 36, 134)
	descFrame.BackgroundTransparency = 0.06
	make("UICorner", { CornerRadius = UDim.new(0, 22) }, descFrame)
	local desc = kit.text(descFrame, "DescLabel", (W - 36) / 2, 67, 21, { Width = W - 70, Plain = true, Lines = 4.4 })
	-- Uzun açıklama kutuya sığana kadar küçülür.
	desc.TextScaled = true
	make("UITextSizeConstraint", { MaxTextSize = 21 }, desc)

	local badge = frame(content, "BadgeFrame", W - 38, 42, 116, 44)
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.BackgroundColor3 = WHITE
	badge.BackgroundTransparency = 0
	badge.Rotation = 7
	badge.ZIndex = 4
	local badgeStroke = kit.border(badge, BADGE_NEW_INK, 5, 14)
	local badgeGradient = make("UIGradient", { Rotation = 90, Color = BADGE_NEW }, badge) :: UIGradient
	local badgeLabel = kit.text(badge, "BadgeLabel", 58, 21, 22, { Width = 104, Ink = BADGE_NEW_INK })

	local cover = image(body, "ui_card_back", 0, 0, W, H)
	cover.Name = "BackImage"
	centered(cover, W / 2, H / 2)
	cover.ZIndex = 6
	kit.border(cover, DesignKit.INK, 7, 34)
	local leak = make("Frame", {
		Name = "LeakFrame",
		BackgroundColor3 = Color3.fromRGB(255, 226, 90),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
	}, cover) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 34) }, leak)

	local pops: { Pop } = {}
	for order, object in { name, kind, pips, row, descFrame } :: { GuiObject } do
		local delay = ({ 0.1, 0.17, 0.23, 0.23, 0.28 })[order]
		pops[order] = { Object = object, Scale = make("UIScale", {}, object), Delay = delay }
	end
	return {
		Button = button,
		BodyScale = bodyScale,
		Shadow = shadow,
		Face = face,
		FaceGradient = faceGradient,
		FaceStroke = faceStroke,
		Shine = shine,
		Back = cover,
		Leak = leak,
		Glow = glow,
		Halo = halo,
		Ring = ring,
		RingStroke = ringStroke,
		Icon = icon,
		OldIcon = oldIcon,
		Flash = flash,
		Name = name,
		Kind = kind,
		Desc = desc,
		DescFrame = descFrame,
		Pips = pips,
		PipDots = dots,
		PipStrokes = dotStrokes,
		EvolveRow = row,
		RowOld = rowOld,
		RowNew = rowNew,
		Badge = badge,
		BadgeScale = make("UIScale", {}, badge),
		BadgeLabel = badgeLabel,
		BadgeGradient = badgeGradient,
		BadgeStroke = badgeStroke,
		Pops = pops,
		X = x,
		View = nil,
		Mode = "Normal" :: "Normal",
		Flip = 0,
		Reveal = 0,
	}
end

function CardStage.Build(screen: ScreenGui)
	gui = screen
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local kit = DesignKit.new()
	dim = make("Frame", {
		Name = "DimFrame",
		Active = true, -- arkadaki oyuna tıklanmasın
		BackgroundColor3 = DIM,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(-200, -200),
		Size = UDim2.new(1, 400, 1, 400),
		ZIndex = 0,
	}, screen) :: Frame
	root = make("Frame", {
		Name = "CardPickFrame",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
	}, screen) :: Frame

	local stagePc = at((1920 - STAGE_W) / 2, 260, 1)
	local stagePhone = at((844 - STAGE_W * 0.47) / 2, 49, 0.47)
	-- Işınlar başlığın ve düğmelerin de arkasında kalır.
	local behind = kit.group(root, "RaysFrame", "Center", STAGE_W, STAGE_H, stagePc, stagePhone)
	behind.ZIndex = 0
	rays = image(behind, "ui_fx_ray", 0, 0, 1240)
	rays.Name = "RaysImage"
	rays.AnchorPoint = Vector2.new(0.5, 0.5)
	local header = kit.group(root, "HeaderFrame", "Center", 1200, 140, at(360, 40, 1), at(206, 2, 0.36))
	titleLabel = kit.text(header, "TitleLabel", 600, 54, 78, { Width = 1200, Color = PIP_ON })
	titleScale = make("UIScale", {}, titleLabel)
	subtitleLabel = kit.text(header, "SubtitleLabel", 600, 122, 28, { Width = 1000, Phone = 36 })
	local clock = kit.group(root, "TimerFrame", "Center", 640, 70, at(640, 183, 1), at(580, 34, 0.36))
	local track = kit.bar(clock, "TimerBarFrame", 20, 23, 600, 24, "Gold", "TimerFillFrame")
	timerFill = track.Fill :: Frame
	timerFill.Size = UDim2.fromScale(1, 1)
	local bubble = frame(clock, "TimerBubble", 578, 4, 62, 62)
	bubble.BackgroundColor3 = WHITE
	bubble.BackgroundTransparency = 0
	bubble.ZIndex = 3
	kit.border(bubble, BADGE_EVOLVE_INK, 5, 31)
	make("UIGradient", { Rotation = 90, Color = BADGE_EVOLVE }, bubble)
	kit.text(bubble, "TimerLabel", 31, 30, 27, { Width = 54, Color = Color3.fromRGB(90, 42, 0), Plain = true })

	stage = kit.group(root, "CardsFrame", "Center", STAGE_W, STAGE_H, stagePc, stagePhone)
	stage.ZIndex = 3
	darkness = make("Frame", {
		Name = "DarknessFrame",
		BackgroundColor3 = Color3.fromRGB(14, 4, 40),
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(-3000, -2000),
		Size = UDim2.fromOffset(STAGE_W + 6000, 4600),
		ZIndex = 3,
	}, stage) :: Frame
	pillar = make("Frame", {
		Name = "PillarFrame",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = WHITE,
		BorderSizePixel = 0,
		ZIndex = 4,
	}, stage) :: Frame
	local gold = Color3.fromRGB(255, 190, 46)
	make("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, gold),
			ColorSequenceKeypoint.new(0.4, Color3.fromRGB(255, 247, 192)),
			ColorSequenceKeypoint.new(0.5, WHITE),
			ColorSequenceKeypoint.new(0.6, Color3.fromRGB(255, 247, 192)),
			ColorSequenceKeypoint.new(1, gold),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.24, 0.4),
			NumberSequenceKeypoint.new(0.42, 0),
			NumberSequenceKeypoint.new(0.58, 0),
			NumberSequenceKeypoint.new(0.76, 0.4),
			NumberSequenceKeypoint.new(1, 1),
		}),
	}, pillar)
	for index = 1, COUNT do
		cards[index] = buildCard(kit, index)
	end
	stars = Motion.stars(stage, STARS, 7)

	actionsFrame = kit.group(root, "ActionsFrame", "Center", 1000, 100, at(460, 925, 1), at(187, 336, 0.47))
	for index, action in { "Reroll", "Skip", "Banish" } do
		local color = ({ "Blue", "Purple", "Red" })[index]
		local icon = `ui_tree_i_{string.lower(action)}`
		local button = kit.gloss(actionsFrame, `{action}Button`, color, 0, 10, 236, 78, 30, icon)
		local badge = frame(button, "CountFrame", 208, -14, 44, 44)
		badge.BackgroundColor3 = PIP_ON
		badge.BackgroundTransparency = 0
		badge.ZIndex = 5
		kit.border(badge, DesignKit.SKIN_INK[color], 4, 22)
		actionCounts[action] =
			kit.text(badge, "CountLabel", 22, 21, 24, { Width = 38, Color = Color3.fromRGB(90, 42, 0), Plain = true })
		button.Visible = false
		actionButtons[action] = button
	end
	kit.text(actionsFrame, "PickWaitingLabel", 500, 50, 32, { Width = 1000, Phone = 40 }).Visible = false
	headerFrames = { header, clock }

	blur = make("BlurEffect", { Name = "CardPickBlur", Size = BLUR, Enabled = false }, Lighting)
	kit.follow(screen)
end

-- Çizim -----------------------------------------------------------------------------------------

local function drawCard(card: Card, index: number, t: number)
	local arrive = back(phase(t, (index - 1) * 0.09, 0.5), 0.9)
	local x = card.X + (1 - arrive) * (STAGE_W / 2 - card.X)
	local y = CARD_Y + (1 - arrive) * 820
	local turn = (1 - arrive) * (index - (COUNT + 1) / 2) * 26
	local sx, sy = 1, 1
	local flip = card.Flip
	local covered = t < flip + 0.18
	if card.Mode == "Legendary" then
		covered = t < flip + 0.5
		local shake = phase(t, flip - 0.8, 0.8)
		if shake > 0 and shake < 1 then
			turn += math.sin(shake * 34) * 4.6 * shake
		end
		card.Leak.BackgroundTransparency = 1 - 0.85 * shake * shake
		y += keys(phase(t, flip, 1), { { 0, 0 }, { 0.45, -90 }, { 0.68, -96 }, { 0.8, 14 }, { 0.9, -6 }, { 1, 0 } })
		local spin = phase(t, flip, 0.95)
		sx = keys(spin, {
			{ 0, 1 },
			{ 0.1, 0 },
			{ 0.2, 1.05 },
			{ 0.31, 0 },
			{ 0.41, 1.1 },
			{ 0.53, 0 },
			{ 0.74, 1.14 },
			{ 1, 1 },
		})
		sy = keys(spin, { { 0, 1 }, { 0.2, 1.05 }, { 0.74, 1.14 }, { 1, 1 } })
	else
		card.Leak.BackgroundTransparency = 1
		local spin = phase(t, flip, 0.36)
		sx = keys(spin, { { 0, 1 }, { 0.48, 0 }, { 0.52, 0 }, { 0.8, 1.07 }, { 1, 1 } })
		sy = keys(spin, { { 0, 1 }, { 0.48, 1.08 }, { 0.8, 0.98 }, { 1, 1 } })
	end

	-- Seçim ve kapanış: seçilmeyenler düşer, seçilen büyür, sonra küçülerek gider.
	local scale = 1
	if chosen then
		local since = os.clock() - chosenAt
		if chosen == index then
			scale = 1 + 0.12 * back(phase(since, 0, 0.22))
			card.Button.ZIndex = 5
		else
			local fall = phase(since, 0, 0.3)
			y += 900 * fall * fall
			turn += (index - (COUNT + 1) / 2) * 10 * fall
		end
	end
	if closingAt then
		local leave = phase(os.clock(), closingAt, CLOSE_TIME)
		if chosen == index then
			scale *= 1 - leave * leave
		elseif chosen == nil then
			y += 900 * leave * leave
		end
	end
	card.BodyScale.Scale = math.max(scale, 0.01)
	card.Button.Position = UDim2.fromOffset(x, y)
	card.Button.Rotation = turn

	local size = UDim2.fromOffset(W * sx, H * sy)
	card.Face.Size, card.Back.Size, card.Shadow.Size = size, size, size
	card.Back.Visible = covered
	card.Face.Visible = not covered

	local reveal = card.Reveal
	local evolving = card.Mode == "Evolve"
	local iconAt = if evolving then reveal + 1.0 else reveal
	local pop = phase(t, iconAt, 0.42)
	local grown = back(pop, 2.4)
	card.Icon.Visible = pop > 0 and card.Icon.Image ~= ""
	card.Icon.Size = UDim2.fromOffset(280 * lerp(0.2, 1, grown), 280 * lerp(0.2, 1, grown))
	card.Icon.Position = UDim2.fromOffset(W / 2, 64 + 150 * (1 - Motion.out(pop)))
	card.Icon.Rotation = -25 * (1 - grown)
	card.Icon.ImageTransparency = 1 - math.min(pop / 0.35, 1)
	card.Halo.ImageTransparency = 1 - 0.75 * phase(t, reveal, 0.3)

	if evolving then
		local old = phase(t, reveal, 1.2)
		card.OldIcon.Visible = old > 0 and old < 0.87
		local shrink =
			keys(old, { { 0, 0.3 }, { 0.14, 1.1 }, { 0.22, 1 }, { 0.6, 0.96 }, { 0.8, 0.86 }, { 0.87, 0.5 } })
		card.OldIcon.Size = UDim2.fromOffset(280 * shrink, 280 * shrink)
		card.OldIcon.Rotation = if old > 0.3 then math.sin(old * 60) * 11 * old else 0
		local burst = phase(t, reveal + 0.52, 0.8)
		card.Flash.Visible = burst > 0 and burst < 1
		local wide = 280 * keys(burst, { { 0, 0.05 }, { 0.55, 1.1 }, { 0.66, 1.7 }, { 1, 2.2 } })
		card.Flash.Size = UDim2.fromOffset(wide, wide)
		card.Flash.ImageTransparency = keys(burst, { { 0, 1 }, { 0.5, 0 }, { 0.66, 0 }, { 1, 1 } })
	else
		card.OldIcon.Visible = false
		card.Flash.Visible = false
	end

	for _, item in card.Pops do
		local p = phase(t, reveal + item.Delay, 0.34)
		local wanted = true
		if item.Object == card.Pips then
			wanted = card.View ~= nil and (card.View :: CardView).Pips ~= nil
		elseif item.Object == card.EvolveRow then
			wanted = evolving
		end
		item.Object.Visible = wanted and p > 0
		item.Scale.Scale = lerp(0.6, 1, back(p))
	end
	local newest = if card.View then (card.View :: CardView).Pips else nil
	if newest and card.PipDots[newest] then
		local pulse = 24 * (1.14 + 0.14 * math.sin(t * 4.5))
		card.PipDots[newest].Size = UDim2.fromOffset(pulse, pulse)
	end

	local stamp = phase(t, reveal + (if evolving then 1.3 else 0.38), 0.36)
	card.Badge.Visible = stamp > 0 and card.BadgeLabel.Text ~= ""
	local beat = if evolving and stamp >= 1 then 0.06 + 0.06 * math.sin(t * 4) else 0
	card.BadgeScale.Scale = lerp(2.6, 1, back(stamp, 1.2)) + beat

	local gleam = phase(t, reveal + 0.14, 0.55)
	if card.Mode == "Legendary" and t > reveal + 1.4 then
		gleam = phase((t - reveal - 1.4) % 2.6, 0, 1)
	end
	card.Shine.Offset = Vector2.new(lerp(-1, 1, gleam), 0)

	local wave = phase(t, if evolving then reveal + 1.02 else reveal + 0.02, 0.55)
	card.Ring.Visible = wave > 0 and wave < 1
	card.Ring.Size = UDim2.fromOffset(W * lerp(0.94, 1.32, wave), H * lerp(0.94, 1.26, wave))
	card.RingStroke.Transparency = wave
	card.Glow.ImageTransparency = if card.Mode == "Normal" then 1 else 1 - 0.85 * phase(t, reveal, 0.3)
end

local function draw()
	local now = os.clock()
	local t = now - startedAt
	for index, card in cards do
		if card.View then
			drawCard(card, index, t)
		end
	end
	Motion.drawStars(stars, if chosen or closingAt then math.huge else t)

	local legendary = if special and (special :: Card).Mode == "Legendary" and chosen == nil then special else nil
	local open = closingAt == nil
	rays.Visible = legendary ~= nil and t > (legendary :: Card).Flip + 0.5
	darkness.Visible = legendary ~= nil
	pillar.Visible = legendary ~= nil
	root.Position = UDim2.new()
	if legendary then
		local flip = legendary.Flip
		local grow = back(phase(t, flip + 0.5, 0.5), 1.4)
		rays.Size = UDim2.fromOffset(1240 * grow, 1240 * grow)
		rays.Rotation = t * 26
		darkness.BackgroundTransparency = 1
			- 0.78 * keys(phase(t, flip - 1, 2.3), { { 0, 0 }, { 0.22, 1 }, { 0.72, 1 }, { 1, 0 } })
		local beam = phase(t, flip - 0.8, 1.7)
		pillarScale = keys(beam, { { 0, 0.02 }, { 0.2, 0.08 }, { 0.46, 0.2 }, { 0.56, 1.15 }, { 0.78, 1 }, { 1, 0 } })
		pillar.Visible = beam > 0 and beam < 1
		pillar.Size = UDim2.fromOffset(520 * pillarScale, 2400)
		local quake = phase(t, flip + 0.76, 0.42)
		if quake > 0 and quake < 1 then
			local power = 14 * (1 - quake)
			root.Position = UDim2.fromOffset(math.sin(quake * 40) * power, math.cos(quake * 34) * power)
		end
	end

	if t >= soundAt then
		soundAt = math.huge
		Sfx.Play("SoulRare")
	end
	local swapped = t >= titleAt
	titleLabel.Text = if swapped then titles[2] else titles[1]
	titleScale.Scale = lerp(1.7, 1, back(phase(t, if swapped then titleAt else 0, 0.4), 1.5))

	for _, object in headerFrames do
		object.Visible = open
	end
	actionsFrame.Visible = open
	if closingAt then
		local leave = phase(now, closingAt, CLOSE_TIME)
		dim.BackgroundTransparency = lerp(DIM_TRANSPARENCY, 1, leave)
		blur.Size = BLUR * (1 - leave)
		if leave >= 1 then
			CardStage.Hide()
		end
	end
end

-- Dışarıya açık ---------------------------------------------------------------------------------

function CardStage.CardButton(index: number): TextButton
	return cards[index].Button
end

-- Yazılar (dil değişince yeniden çağrılır).
function CardStage.Write(views: { CardView })
	for index, card in cards do
		local view = views[index]
		if view then
			card.View = view
			card.Name.Text, card.Kind.Text, card.Desc.Text = view.Name, view.Kind, view.Desc
			card.BadgeLabel.Text = view.Badge or ""
		end
	end
end

function CardStage.SetTitles(normal: string, highlighted: string, subtitle: string)
	titles[1], titles[2] = normal, highlighted
	subtitleLabel.Text = subtitle
end

local function dress(card: Card, view: CardView)
	local look = if view.Evolve then "Legendary" else view.Rarity
	local colors = DesignKit.CARD_COLORS[look]
	card.FaceGradient.Color = ColorSequence.new(colors.Top, colors.Bottom)
	card.FaceStroke.Color = colors.Ink
	card.RingStroke.Color = colors.Top
	card.DescFrame.BackgroundColor3 = colors.Ink
	for _, label in { card.Name, card.Kind } do
		local stroke = label:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color = colors.Ink
		end
	end
	card.Icon.Image, card.OldIcon.Image = view.Icon, view.OldIcon or ""
	card.RowNew.Image, card.RowOld.Image = view.Icon, view.OldIcon or ""
	card.BadgeGradient.Color = if view.Evolve then BADGE_EVOLVE else BADGE_NEW
	local ink = if view.Evolve then BADGE_EVOLVE_INK else BADGE_NEW_INK
	card.BadgeStroke.Color = ink
	local badgeInk = card.BadgeLabel:FindFirstChildOfClass("UIStroke")
	if badgeInk then
		badgeInk.Color = ink
	end
	for dot, pip in card.PipDots do
		local level = view.Pips or 0
		pip.BackgroundColor3 = if dot < level then PIP_ON elseif dot == level then PIP_NEW else PIP_OFF
		pip.Size = UDim2.fromOffset(24, 24)
		card.PipStrokes[dot].Color = colors.Ink
	end
	card.Button:SetAttribute("Rarity", view.Rarity)
end

-- Kartları dağıtır. Sıra: önce normal kartlar soldan sağa, sonra Efsanevi, en son evrim.
function CardStage.Show(views: { CardView })
	chosen, closingAt, special = nil, nil, nil
	local order: { Card } = {}
	for index, card in cards do
		local view = views[index]
		card.View = view
		card.Button.Visible = view ~= nil
		card.Button.ZIndex = 2
		if view then
			dress(card, view)
			card.Mode = if view.Evolve
				then "Evolve"
				elseif view.Rarity == "Legendary" or view.Rarity == "Mythic" then "Legendary"
				else "Normal"
			table.insert(order, card)
		end
	end
	CardStage.Write(views)
	local rank: { [string]: number } = { Normal = 1, Legendary = 2, Evolve = 3 }
	table.sort(order, function(a: Card, b: Card)
		local ra, rb = rank[a.Mode], rank[b.Mode]
		return if ra == rb then a.X < b.X else ra < rb
	end)
	local clock, used = 0.62, 1
	for _, card in order do
		local view = card.View :: CardView
		local look = if view.Evolve then "Legendary" else view.Rarity
		local colors = { WHITE, DesignKit.CARD_COLORS[look].Top, PIP_ON }
		if card.Mode == "Legendary" then
			clock += 0.85
		elseif card.Mode == "Evolve" then
			clock += 0.2
		end
		card.Flip = clock
		card.Reveal = clock + (if card.Mode == "Legendary" then 0.54 else 0.2)
		if card.Mode == "Normal" then
			local amount = STAR_COUNT[view.Rarity] or 0
			used = Motion.burst(stars, used, amount, card.X, CARD_Y - 70, 360, 40, colors, card.Reveal)
			introEnd = clock + 0.75
			clock += 0.17
		elseif card.Mode == "Legendary" then
			used = Motion.burst(stars, used, STAR_COUNT.Legendary, card.X, CARD_Y - 70, 620, 54, colors, card.Reveal)
			for index = 1, 7 do -- yükselen kıvılcımlar
				local star = stars[used]
				if star then
					star.X, star.Y = card.X - W * 0.42 + (index - 1) * W * 0.14, CARD_Y + H / 2 - 20
					star.Dx, star.Dy, star.Size = 0, -560, 24 + (index % 3) * 10
					star.Start, star.Time, star.Loop = clock + 1.2 + (index * 5 % 7) * 0.31, 2.2, true
					star.Label.ImageColor3 = Color3.fromRGB(255, 246, 168)
					used += 1
				end
			end
			card.Button.ZIndex = 5
			introEnd = clock + 1.35
			clock += 1.3
		else
			used = Motion.burst(stars, used, 22, card.X, CARD_Y - 150, 460, 54, colors, card.Reveal + 1)
			introEnd = clock + 1.95
			clock += 1.3
		end
		if card.Mode ~= "Normal" then
			special = card
		end
	end
	Motion.clearStars(stars, used)
	titleAt, soundAt = math.huge, math.huge
	if special then
		titleAt = special.Reveal + (if special.Mode == "Evolve" then 1 else 0.16)
		soundAt = if special.Mode == "Evolve" then special.Reveal + 0.95 else special.Flip + 0.45
		rays.Position = UDim2.fromOffset(special.X, CARD_Y)
		pillar.Position = UDim2.fromOffset(special.X, CARD_Y)
	end
	startedAt = os.clock()
	dim.Active = true
	dim.BackgroundTransparency = DIM_TRANSPARENCY
	blur.Size, blur.Enabled = BLUR, true
	gui.Enabled = true
	if connection == nil then
		connection = RunService.RenderStepped:Connect(draw)
	end
	draw()
end

-- Açılış sürüyorsa sona atlar (true); sürmüyorsa bir şey yapmaz.
function CardStage.Skip(): boolean
	if os.clock() - startedAt >= introEnd then
		return false
	end
	startedAt = os.clock() - introEnd
	return true
end

-- index: seçilen kart; 0: hiçbiri.
function CardStage.Pick(index: number)
	chosen, chosenAt = index, os.clock()
	startedAt = math.min(startedAt, os.clock() - introEnd)
end

-- Kısa çıkış animasyonuyla kapatır.
function CardStage.Close()
	if gui.Enabled and closingAt == nil then
		closingAt = os.clock()
		dim.Active = false -- run sürerken tıklamalar oyuna geçsin
	end
end

function CardStage.Hide()
	if connection then
		connection:Disconnect()
		connection = nil
	end
	closingAt = nil
	gui.Enabled = false
	blur.Enabled = false
end

function CardStage.SetTimer(ratio: number)
	timerFill.Size = UDim2.fromScale(math.clamp(ratio, 0, 1), 1)
end

-- Yenile / Atla / Sürgün: hakkı kalanlar yan yana, ortalanmış. counts nil: hepsi gizli.
function CardStage.SetActions(counts: { [string]: number }?, banishing: boolean)
	local shown: { TextButton } = {}
	for _, action in { "Reroll", "Skip", "Banish" } do
		local button = actionButtons[action]
		local left = if counts then counts[action] or 0 else 0
		button.Visible = left > 0
		if left > 0 then
			actionCounts[action].Text = tostring(left)
			table.insert(shown, button)
		end
	end
	for index, button in shown do
		button.Position = UDim2.fromOffset(500 + (index - (#shown + 1) / 2) * 266, 49)
	end
	DesignKit.setGloss(actionButtons.Banish, if banishing then "Gold" else "Red")
end

return CardStage
