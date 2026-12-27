--!strict
-- Run HUD'ının ve bildirimin parçalarını kurar. Mantık UIController'da (adlar docs/UI-sozlesmesi.md); kart seçimi Util/CardStage;
-- yardımcılar ve PC/telefon yerleşimi Util/DesignKit. Yetenek düğmesi antrenman ekranında da kullanılır.
-- Her grubun içinde aynı adlı bir parça var (TimerFrame, VitalsFrame ...): kod onu gizler, grubu DesignKit yerleştirir.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local DesignKit = require(script.Parent.DesignKit)
local UiBuild = require(script.Parent.UiBuild)

local make = UiBuild.make
local at, frame, image = DesignKit.at, DesignKit.frame, DesignKit.image
local WHITE = Color3.new(1, 1, 1)
local NIGHT = Color3.fromRGB(44, 11, 108) -- yazı kenarı
local PIP_ON, PIP_OFF = Color3.fromRGB(255, 226, 74), Color3.fromRGB(38, 20, 74)

local ABILITY_SHARE, GLYPH_SHARE = 0.86, 0.62 -- ikonun ve genel simgenin düğmeye oranı

local WEAPON_SLOTS, PIPS = 6, Config.Progression.WeaponMaxLevel
local PIP_STEP = math.min(13, 66 / (PIPS - 1)) -- noktalar 76 genişlikteki yuvaya sığar
local MAX_STEPS = 12 -- kontrol noktası çubuğunda en fazla bölme

local HudView = {}

HudView.PIPS = PIPS

local function glyph(parent: Instance, key: string, x: number, y: number, w: number, h: number?): ImageLabel
	local object = image(parent, key, x, y, w, h)
	object.BackgroundTransparency = 1
	object.ScaleType = Enum.ScaleType.Fit
	return object
end

-- Beklemede yetenek düğmesinin üstünü örten koyu dilimin yarısı (soldaki ya da sağdaki yarım daire).
local function coolHalf(holder: Frame, name: string, right: boolean, size: number)
	local clip = frame(holder, name, if right then size / 2 else 0, 0, size / 2, size)
	clip.ClipsDescendants = true
	clip.ZIndex = 3
	clip.Visible = false
	local disc = frame(clip, "Disc", if right then -size / 2 else 0, 0, size, size)
	disc.BackgroundColor3 = Color3.fromRGB(24, 10, 58)
	disc.BackgroundTransparency = 0
	make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, disc)
	make("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.28),
			NumberSequenceKeypoint.new(0.499, 0.28),
			NumberSequenceKeypoint.new(0.5, 1),
			NumberSequenceKeypoint.new(1, 1),
		}),
	}, disc)
end

-- Yetenek düğmesinin örtüsü: ratio 1 tamamen kapalı, 0 hazır; saat yönünde açılır.
function HudView.setCooldown(button: Instance, ratio: number)
	local angle = math.clamp(ratio, 0, 1) * 360
	for name, turn in { CoolLeft = math.min(angle, 180), CoolRight = math.max(angle - 180, 0) } do
		local clip = button:FindFirstChild(name)
		local disc = clip and clip:FindFirstChild("Disc")
		local gradient = disc and disc:FindFirstChildOfClass("UIGradient")
		if clip and clip:IsA("GuiObject") and gradient then
			clip.Visible = turn > 0
			-- Önce sağ yarı 12'den 6'ya açılır, sonra sol yarı 6'dan 12'ye.
			gradient.Rotation = (if name == "CoolLeft" then 180 else 360) - turn
		end
	end
end

-- Q ve ulti düğmesinin ikonu: yeteneğin kendi ikonu (Config IconAssetId), yoksa genel simge (glyphKey).
function HudView.setAbilityIcon(button: Instance, assetId: string?, glyphKey: string)
	local icon = button:FindFirstChild("IconImage")
	if not (icon and icon:IsA("ImageLabel")) then
		return
	end
	local share = if assetId then ABILITY_SHARE else GLYPH_SHARE
	if assetId then
		icon.Image = assetId
	else
		DesignKit.setImage(icon, glyphKey)
	end
	icon.BackgroundTransparency = 1
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.Size = UDim2.fromScale(share, share)
	local dark = button:FindFirstChild("DarkFrame", true)
	if dark and dark:IsA("GuiObject") then
		dark.Visible = assetId ~= nil
	end
end

-- Yuvarlak yetenek düğmesi (Util/SoulHud bağlar): ikon, bekleme örtüsü ve sayısı, PC'de tuşun harfi.
-- key: Config/UiImages'taki ikon; verilmezse ikonu SoulHud yazar (kuşanılan Soul).
function HudView.ability(
	kit: DesignKit.Kit,
	parent: Instance,
	name: string,
	color: string,
	x: number,
	y: number,
	size: number,
	key: string?,
	glyphKey: string?
): Frame
	local tone = DesignKit.TILE_COLORS[color]
	local holder = frame(parent, name, x, y, size, size)
	holder.Visible = false
	make("UIScale", {}, holder)
	local ring = frame(holder, "Ring", -5, -5, size + 10, size + 10)
	kit.border(ring, WHITE, 3, size / 2 + 5).Transparency = 0.25
	local body = frame(holder, "Body", 0, 0, size, size)
	body.BackgroundColor3 = WHITE
	body.BackgroundTransparency = 0
	make("UIGradient", { Color = ColorSequence.new(tone.Top, tone.Bottom), Rotation = 90 }, body)
	kit.border(body, tone.Ink, 5, size / 2)
	-- Yeteneğin kendi ikonu varsa arkasında koyu zemin (ikonlar koyu zemine göre çizildi).
	local dark = frame(body, "DarkFrame", 0, 0, size, size)
	dark.BackgroundColor3 = DesignKit.ABILITY_BACK
	dark.BackgroundTransparency = 0
	dark.Visible = false
	make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, dark)
	local share = if glyphKey then GLYPH_SHARE else 0.8
	local icon = DesignKit.icon(holder, size * (1 - share) / 2, size * (1 - share) / 2, size * share)
	icon.ZIndex = 2
	if glyphKey then
		DesignKit.setImage(icon, glyphKey)
		icon.BackgroundTransparency = 1
	else
		icon.Visible = false
	end
	coolHalf(holder, "CoolRight", true, size)
	coolHalf(holder, "CoolLeft", false, size)
	local count = kit.text(holder, "CooldownLabel", size / 2, size / 2, size * 0.4, { Width = size })
	count.ZIndex = 4
	if key then
		local side = size * 0.24 + 10
		local badge = frame(holder, "KeyBadge", size - side * 0.8, size - side * 0.75, side, side)
		badge.BackgroundColor3 = WHITE
		badge.BackgroundTransparency = 0
		badge.ZIndex = 5
		kit.border(badge, DesignKit.INK, 3, side * 0.28)
		kit.text(badge, "KeyLabel", side / 2, side / 2, side * 0.6, {
			Width = side,
			Clean = true,
			Color = DesignKit.INK,
		}).Text =
			key
	end
	return holder
end

-- Silah yuvası: nadirlik renginde kart, altında seviye noktaları; evrimde "EVRİM" etiketi, kapalıysa kilit.
local function weaponSlot(kit: DesignKit.Kit, parent: Instance, index: number)
	local slot = frame(parent, `WeaponSlot_{index}`, (index - 1) * 88, 12, 76, 88)
	local empty = kit.slate(slot, "EmptyFrame", 0, 0, 76, 88, 16)
	empty.BackgroundTransparency = 0.45
	kit.border(empty, DesignKit.INK, 3, 16).Transparency = 0.5
	local tile = kit.tile(slot, "TileFrame", "Grey", 0, 0, 76, 88, 16)
	tile.Dots.Visible = false
	tile.Frame.Visible = false
	local icon = DesignKit.icon(tile.Frame, 6, 0, 64)
	icon.Name = "WeaponIcon"
	icon.ZIndex = 3
	local pips = frame(tile.Frame, "PipsFrame", 0, 64, 76, 16)
	pips.ZIndex = 4
	for pip = 1, PIPS do
		local dot = frame(pips, `Pip_{pip}`, 38 + (pip - (PIPS + 1) / 2) * PIP_STEP - 5, 3, 10, 10)
		dot.BackgroundColor3 = PIP_OFF
		dot.BackgroundTransparency = 0
		make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, dot)
		make("UIStroke", { Color = DesignKit.INK, Thickness = 2 }, dot)
	end
	local tag, label = kit.tag(tile.Frame, "EvolvedFrame", "Gold", 3, -14, 70, 24, 13)
	UiBuild.setText(label, "UI.Hud.Evolved")
	tag.Visible = false
	local lock = glyph(slot, "ui_i_padlock", 24, 28, 28)
	lock.Name = "LockImage"
	lock.ImageTransparency = 0.25
	lock.Visible = false
	make("UIScale", {}, slot)
end

function HudView.hud(screen: ScreenGui)
	local kit = DesignKit.new()
	local text = kit.text
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local function part(
		name: string,
		side: DesignKit.Side,
		w: number,
		h: number,
		pc: DesignKit.Place,
		phone: DesignKit.Place
	): Frame
		return frame(kit.group(screen, `{name}Group`, side, w, h, pc, phone), name, 0, 0, w, h)
	end

	-- Üst orta: süre, raund ya da gece, kontrol noktasına kalan dalgalar.
	local timer = part("TimerFrame", "Center", 520, 240, at(765, 8, 0.75), at(328, 2, 0.36))
	text(timer, "TimerLabel", 260, 48, 64, { Width = 300, Ink = NIGHT })
	local round, roundLabel = kit.tag(timer, "RoundFrame", "Gold", 180, 88, 160, 44, 24)
	roundLabel.Name = "RoundLabel"
	round.Visible = false
	local night, nightLabel = kit.tag(timer, "NightFrame", "Purple", 125, 88, 270, 44, 24)
	nightLabel.Name = "EndlessLabel"
	night.Visible = false
	local endless = frame(timer, "EndlessFrame", 0, 0, 520, 240)
	endless.Visible = false
	glyph(endless, "ui_run_moon", -30, 6, 104).Name = "MoonImage"
	local steps = math.clamp(Config.EndlessNight.CheckpointEvery, 1, MAX_STEPS)
	local width = 484 / steps
	for index = 1, steps do
		local step = frame(endless, `Step_{index}`, 18 + (index - 1) * width, 158, width - 6, 16)
		step.BackgroundTransparency = 0
		step.BackgroundColor3 = PIP_OFF
		make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, step)
		make("UIStroke", { Color = DesignKit.INK, Thickness = 3 }, step)
	end
	text(endless, "CheckpointLabel", 260, 204, 22, { Width = 480, Ink = NIGHT, Phone = 28 })

	-- Endless Night hızı, sağda altının altında.
	local speed = part("SpeedFrame", "Right", 240, 72, at(1690, 78, 0.75), at(730, 34, 0.42))
	kit.gloss(speed, "EndlessSpeedButton", "Purple", 0, 0, 240, 68, 27, "ui_run_fast", true)

	-- Ortadaki kısa yazılar.
	local banner = kit.group(screen, "BannerFrame", "Center", 1000, 140, at(585, 200, 0.75), at(212, 88, 0.42))
	local bannerLabel = text(banner, "RoundBannerLabel", 500, 70, 100, { Width = 1000, Ink = NIGHT })
	bannerLabel.Visible = false
	make("UIScale", {}, bannerLabel)
	local waiting = kit.group(screen, "WaitingFrame", "Center", 1000, 110, at(585, 310, 0.75), at(212, 134, 0.42))
	text(waiting, "TeamWaitLabel", 500, 28, 32, { Width = 1000, Ink = NIGHT }).Visible = false
	text(waiting, "WaitingLabel", 500, 80, 32, { Width = 1000, Ink = NIGHT }).Visible = false

	-- Sol alt: silahlar (telefonda sol üst, joystick altta).
	local slots = part("WeaponSlotsFrame", "Left", 520, 104, at(40, 968, 0.75), at(12, 46, 0.37))
	for index = 1, WEAPON_SLOTS do
		weaponSlot(kit, slots, index)
	end

	-- Alt orta: takım seviyesi, can ve XP.
	local vitals = part("VitalsFrame", "Center", 708, 130, at(694, 960, 0.75), at(299, 338, 0.35))
	local health = kit.bar(vitals, "HealthBarFrame", 90, 22, 618, 56, "Red", "HealthFillFrame")
	health.Label.Name = "HealthLabel"
	health.Label.Position = UDim2.fromOffset(330, 28)
	-- Seviye rozetinin hemen sağında: ortadaki yazı kalkanla uzayınca ("224 / 224 (+30)") kalp sayıyı örtmesin.
	local heart = glyph(health.Frame, "ui_run_heart", 46, 12, 34)
	heart.Name = "HeartImage"
	heart.ZIndex = 3
	make("UIScale", {}, heart)
	kit.bar(vitals, "XpBarFrame", 90, 88, 618, 34, "Blue", "XpFillFrame")
	-- Seviye: mavi halkanın içinde sadece sayı.
	local badge = frame(vitals, "LevelFrame", 5, 13, 112, 112)
	badge.ZIndex = 4
	make("UIScale", {}, badge)
	local ring = frame(badge, "RingFrame", 0, 0, 112, 112)
	ring.BackgroundColor3 = WHITE
	ring.BackgroundTransparency = 0
	make("UIGradient", {
		Color = ColorSequence.new(Color3.fromRGB(126, 228, 255), Color3.fromRGB(36, 142, 240)),
		Rotation = 90,
	}, ring)
	kit.border(ring, DesignKit.INK, 4, 56)
	local core = frame(badge, "CoreFrame", 11, 11, 90, 90)
	core.BackgroundColor3 = Color3.fromRGB(38, 20, 84)
	core.BackgroundTransparency = 0
	make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, core)
	text(badge, "LevelLabel", 56, 56, 54, { Width = 84, Ink = DesignKit.INK }).ZIndex = 3

	-- Sağ alt: Soul yetenekleri; telefonda zıplama düğmesinin solunda, tuş harfi yok.
	local abilities = part("SoulAbilitiesFrame", "Right", 400, 156, at(1590, 938, 0.75), at(658, 206, 0.44))
	HudView.ability(kit, abilities, "PassiveFrame", "Purple", 6, 64, 84)
	HudView.ability(kit, abilities, "SkillButton", "Orange", 112, 38, 114, "Q", "ui_run_skill")
	HudView.ability(kit, abilities, "UltiButton", "Red", 248, 8, 140, "R", "ui_run_ulti")
	kit.follow(screen, function(layout)
		for _, object in abilities:GetDescendants() do
			if object.Name == "KeyBadge" and object:IsA("GuiObject") then
				object.Visible = not layout.IsPhone
			end
		end
	end)
end

-- Silah yuvasını yazar. icon nil: boş yuva; locked: oyuncunun açmadığı yuva.
function HudView.setSlot(
	slot: Instance,
	icon: string?,
	rarity: string,
	level: number,
	evolved: boolean,
	locked: boolean
)
	local tile = slot:FindFirstChild("TileFrame") :: Frame
	local lock = slot:FindFirstChild("LockImage") :: ImageLabel
	tile.Visible = icon ~= nil
	lock.Visible = locked and icon == nil
	if icon == nil then
		return
	end
	local tone = DesignKit.TILE_COLORS[rarity] or DesignKit.TILE_COLORS.Grey
	local face = tile:FindFirstChild("FaceFrame") :: Frame
	local fill, outline = face:FindFirstChildOfClass("UIGradient"), face:FindFirstChildOfClass("UIStroke")
	if fill and outline then
		fill.Color = ColorSequence.new(tone.Top, tone.Bottom)
		outline.Color = tone.Ink
	end
	(tile:FindFirstChild("WeaponIcon") :: ImageLabel).Image = icon;
	(tile:FindFirstChild("EvolvedFrame") :: Frame).Visible = evolved
	local pips = tile:FindFirstChild("PipsFrame") :: Frame
	for index = 1, PIPS do
		(pips:FindFirstChild(`Pip_{index}`) :: Frame).BackgroundColor3 = if evolved or index <= level
			then PIP_ON
			else PIP_OFF
	end
end

-- Kontrol noktasına kalan dalgalar: dolan bölmeler mor, sonuncusu (kontrol noktası) sarı.
function HudView.setSteps(endless: Instance, left: number)
	local steps = math.clamp(Config.EndlessNight.CheckpointEvery, 1, MAX_STEPS)
	local filled = math.round((1 - left / Config.EndlessNight.CheckpointEvery) * steps)
	for index = 1, steps do
		local step = endless:FindFirstChild(`Step_{index}`)
		if step and step:IsA("Frame") then
			step.BackgroundColor3 = if index <= filled
				then Color3.fromRGB(202, 140, 255)
				elseif index == steps then Color3.fromRGB(226, 172, 44)
				else PIP_OFF
		end
	end
end

function HudView.notice(screen: ScreenGui)
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local kit = DesignKit.new(1.18)
	local group = kit.group(screen, "NoticeGroup", "Center", 760, 76, at(656, 190, 0.8), at(248, 66, 0.46))
	local bar = kit.slate(group, "NoticeFrame", 0, 0, 760, 76, 24)
	bar.BackgroundTransparency = 0.18
	bar.Visible = false
	local _, mark = kit.tag(bar, "BadgeFrame", "Gold", 16, 14, 48, 48, 32)
	mark.Text = "!"
	kit.text(bar, "NoticeLabel", 406, 38, 24, { Width = 660, Clean = true })
	kit.follow(screen)
end

return HudView
