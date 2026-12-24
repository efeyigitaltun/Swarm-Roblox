--!strict
-- Evrim kartı seçilince oynayan tam ekran sahne (~3,6 sn): eski silah titrer, 5 seviye küresi dönerek içine girer,
-- patlar, "EVRİM!" yazısıyla yeni silah çıkar ve silah yuvasına uçar. Run o sırada durur (sunucu
-- Config/Progression EvolveSceneTime kadar bekler); tıklayınca sahne biter ve onSkip çağrılır.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local DesignKit = require(script.Parent.DesignKit)
local Motion = require(script.Parent.Motion)
local Sfx = require(script.Parent.Sfx)
local UiBuild = require(script.Parent.UiBuild)

local make = UiBuild.make
local at, frame, image = DesignKit.at, DesignKit.frame, DesignKit.image
local phase, lerp, back, keys = Motion.phase, Motion.lerp, Motion.back, Motion.keys

local CX, CY = 960, 500
local BURST = 1.56 -- patlama anı
local LEAVE = Config.Progression.EvolveSceneTime -- run'ın yeniden başladığı an: arka plan kalkar, silah uçar
local FLY = 0.5
local ORBS = 5
local WHITE = Color3.new(1, 1, 1)
local YELLOW = Color3.fromRGB(255, 243, 107)
local INK = Color3.fromRGB(122, 26, 0)
local COLORS = { WHITE, YELLOW, Color3.fromRGB(255, 138, 30), Color3.fromRGB(255, 90, 60) }

local EvolveScene = {}

local gui: ScreenGui
local backdrop: TextButton
local stage: Frame
local glow: ImageLabel
local raysBack: ImageLabel
local raysFront: ImageLabel
local core: ImageLabel
local oldIcon: ImageLabel
local newIcon: ImageLabel
local orbs: { Frame } = {}
local wave: Frame
local waveStroke: UIStroke
local stars: { Motion.Star } = {}
local fromLabel: TextLabel
local titleLabel: TextLabel
local titleScale: UIScale
local nameLabel: TextLabel
local nameScale: UIScale
local startedAt = 0
local target: GuiObject? = nil
local onSkip: (() -> ())? = nil
local sounded = false
local connection: RBXScriptConnection? = nil

local function centered(object: GuiObject)
	object.AnchorPoint = Vector2.new(0.5, 0.5)
	object.Position = UDim2.fromOffset(CX, CY)
end

local function resize(object: GuiObject, size: number)
	object.Size = UDim2.fromOffset(size, size)
end

local function build(screen: ScreenGui)
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local kit = DesignKit.new()
	backdrop = make("TextButton", {
		Name = "BackdropButton",
		AutoButtonColor = false,
		BackgroundColor3 = Color3.fromRGB(92, 18, 44),
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(-200, -200),
		Size = UDim2.new(1, 400, 1, 400),
		Text = "",
		ZIndex = 0,
	}, screen) :: TextButton
	stage = kit.group(screen, "SceneFrame", "Center", 1920, 1080, at(0, 0, 1), at(75, 0, 0.361))
	glow = image(stage, "ui_fx_flash", 0, 0, 1900)
	centered(glow)
	glow.ImageColor3 = Color3.fromRGB(255, 122, 30)
	raysBack = image(stage, "ui_fx_ray", 0, 0, 2300)
	centered(raysBack)
	raysFront = image(stage, "ui_fx_ray", 0, 0, 1700)
	centered(raysFront)
	raysFront.ZIndex = 2
	wave = frame(stage, "WaveFrame", 0, 0, 560, 560)
	centered(wave)
	wave.ZIndex = 3
	waveStroke = kit.border(wave, Color3.fromRGB(255, 243, 160), 26)
	make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, wave)
	oldIcon = DesignKit.icon(stage, 0, 0, 460)
	oldIcon.Name = "OldIconImage"
	centered(oldIcon)
	oldIcon.ZIndex = 3
	for index = 1, ORBS do
		local orb = frame(stage, "OrbFrame", 0, 0, 60, 60)
		orb.AnchorPoint = Vector2.new(0.5, 0.5)
		orb.BackgroundTransparency = 0
		orb.BackgroundColor3 = WHITE
		orb.ZIndex = 4
		make("UIGradient", { Rotation = 60, Color = ColorSequence.new(WHITE, Color3.fromRGB(255, 181, 46)) }, orb)
		kit.border(orb, INK, 6)
		make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, orb)
		orbs[index] = orb
	end
	core = image(stage, "ui_fx_flash", 0, 0, 100)
	core.Name = "CoreImage"
	centered(core)
	core.ZIndex = 6
	stars = Motion.stars(stage, 44, 5)
	newIcon = DesignKit.icon(stage, 0, 0, 640)
	newIcon.Name = "NewIconImage"
	centered(newIcon)
	newIcon.ZIndex = 7
	fromLabel = kit.text(stage, "FromLabel", CX, 830, 54, { Width = 1200, Ink = INK })
	titleLabel = kit.text(stage, "TitleLabel", CX, 110, 130, { Width = 1700, Color = YELLOW, Ink = INK })
	titleLabel.ZIndex = 8
	titleScale = make("UIScale", {}, titleLabel)
	nameLabel = kit.text(stage, "NameLabel", CX, 884, 80, { Width = 1500, Ink = INK })
	nameLabel.ZIndex = 8
	nameScale = make("UIScale", {}, nameLabel)
	kit.follow(screen)
	backdrop.Activated:Connect(function()
		if os.clock() - startedAt < LEAVE then
			startedAt = os.clock() - LEAVE
			if onSkip then
				onSkip()
			end
		end
	end)
end

local function stop()
	if connection then
		connection:Disconnect()
		connection = nil
	end
	gui.Enabled = false
end

local function draw()
	local t = os.clock() - startedAt
	local leave = phase(t, LEAVE, 0.25)
	local shown = t < LEAVE
	backdrop.BackgroundTransparency = math.max(1 - phase(t, 0, 0.16), leave)
	backdrop.Active = shown
	backdrop.Visible = leave < 1
	glow.ImageTransparency = math.max(0.35, leave)
	raysBack.Rotation, raysFront.Rotation = t * 16, -t * 20
	raysBack.ImageTransparency = math.max(0.6, leave)
	raysFront.Visible = t > BURST and shown
	resize(raysFront, 1700 * back(phase(t, BURST, 0.45), 1.3))

	local old = phase(t, 0, 1.6)
	oldIcon.Visible = old < 0.95
	resize(
		oldIcon,
		460 * keys(old, { { 0, 0.2 }, { 0.1, 1.12 }, { 0.16, 1 }, { 0.64, 1 }, { 0.85, 0.88 }, { 0.95, 0.5 } })
	)
	oldIcon.Rotation = if old > 0.42 then math.sin(old * 52) * 10 * old else 0
	fromLabel.Visible = old > 0.04 and old < 0.93

	for index, orb in orbs do
		local p = phase(t, 0.25 + (index - 1) * 0.03, 1.25)
		orb.Visible = p > 0 and p < 1
		local angle = (index - 1) / ORBS * math.pi * 2 + p * p * math.pi * 3
		local radius = keys(p, { { 0, 470 }, { 0.14, 390 }, { 0.4, 350 }, { 0.75, 170 }, { 1, 0 } })
		orb.Position = UDim2.fromOffset(CX + math.sin(angle) * radius, CY - math.cos(angle) * radius)
		resize(orb, 60 * keys(p, { { 0, 0.2 }, { 0.14, 1.1 }, { 0.4, 1 }, { 1, 0.5 } }))
	end

	local heat = phase(t, 0.7, 1.1)
	core.Visible = heat > 0 and heat < 1
	resize(core, 700 * keys(heat, { { 0, 0 }, { 0.3, 0.3 }, { 0.72, 0.9 }, { 0.78, 0.75 }, { 0.84, 4 }, { 1, 5 } }))
	core.ImageTransparency = keys(heat, { { 0, 1 }, { 0.3, 0.2 }, { 0.72, 0 }, { 0.84, 0 }, { 1, 1 } })

	local ripple = phase(t, BURST, 0.7)
	wave.Visible = ripple > 0 and ripple < 1
	resize(wave, 560 * lerp(0.3, 2.6, Motion.out(ripple)))
	waveStroke.Transparency = ripple
	Motion.drawStars(stars, t)

	local quake = phase(t, BURST, 0.5)
	local power = if quake > 0 and quake < 1 then 16 * (1 - quake) else 0

	-- Yeni silah: çıkar, hafifçe yüzer, sonunda yuvaya uçar.
	local born = phase(t, BURST, 0.6)
	newIcon.Visible = born > 0
	local size = 640 * lerp(0.1, 1, back(born, 2.2))
	local x = CX + math.sin(quake * 40) * power
	local y = CY + math.cos(quake * 34) * power - 7 * (1 - math.cos(math.max(t - 2.2, 0) * 4.5))
	local fly = phase(t, LEAVE, FLY)
	if fly > 0 then
		local scale = math.max(stage.AbsoluteSize.X / 1920, 0.01)
		local spot = target
		local goal: Vector2 = if spot
			then (spot.AbsolutePosition + spot.AbsoluteSize / 2 - stage.AbsolutePosition) / scale
			else Vector2.new(CX, 1200)
		local eased = fly * fly * (2.2 * fly - 1.2)
		x, y = lerp(x, goal.X, eased), lerp(y, goal.Y, eased)
		size = lerp(size, if spot then spot.AbsoluteSize.X / scale else 80, fly)
	end
	newIcon.Position = UDim2.fromOffset(x, y)
	newIcon.Rotation = -160 * (1 - Motion.out(born))
	resize(newIcon, size)

	local word = phase(t, BURST + 0.19, 0.42)
	titleLabel.Visible = word > 0 and shown
	titleScale.Scale = lerp(2.6, 1, back(word, 1.3))
	local label = phase(t, BURST + 0.39, 0.4)
	nameLabel.Visible = label > 0 and shown
	nameScale.Scale = lerp(2.2, 1, back(label, 1.3))

	if not sounded and t >= BURST then
		sounded = true
		Sfx.Play("SoulMythic")
	end
	if fly >= 1 then
		stop()
	end
end

export type Weapon = { Icon: string, Name: string }

-- slot: yeni silahın uçacağı yuva (HUD). skipped: oyuncu sahneyi atlayınca.
function EvolveScene.Play(old: Weapon, new: Weapon, title: string, slot: GuiObject?, skipped: () -> ())
	oldIcon.Image, newIcon.Image = old.Icon, new.Icon
	fromLabel.Text, nameLabel.Text, titleLabel.Text = old.Name, new.Name, title
	target, onSkip, sounded = slot, skipped, false
	Motion.clearStars(stars, Motion.burst(stars, 1, #stars, CX, CY, 980, 80, COLORS, BURST + 0.04))
	startedAt = os.clock()
	gui.Enabled = true
	if connection == nil then
		connection = RunService.RenderStepped:Connect(draw)
	end
	draw()
end

function EvolveScene.Init()
	gui = UiBuild.screen("EvolveGui", { TitleLabel = "TextLabel" }, build, { Enabled = false, DisplayOrder = 8 })
end

return EvolveScene
