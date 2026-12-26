--!strict
-- Run'a özel ekranların parçalarını kurar (RunGui): boss çubuğu, "Düştün!" ekranı, sonuç ekranı, sersemleme yazısı.
-- Mantık RunController'da (adlar docs/UI-sozlesmesi.md), yardımcılar Util/DesignKit, sonuçtaki takım Util/TeamStage.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Chests = require(ReplicatedStorage.Shared.Progression.Chests)
local DesignKit = require(script.Parent.DesignKit)
local TeamStage = require(script.Parent.TeamStage)
local UiBuild = require(script.Parent.UiBuild)

local make = UiBuild.make
local at, frame, image = DesignKit.at, DesignKit.frame, DesignKit.image
local WHITE = Color3.new(1, 1, 1)
local NIGHT = Color3.fromRGB(44, 11, 108)
local BLOOD = Color3.fromRGB(92, 7, 32)
local SMALL = 390 / 1080 -- tasarımın telefondaki boyu
local FULL_PC, FULL_PHONE = at(0, 0, 1), at((844 - 1920 * SMALL) / 2, 0, SMALL)

local RunView = {}

RunView.CONFETTI = 44
local CONFETTI = {
	Color3.fromRGB(255, 226, 74),
	Color3.fromRGB(94, 220, 255),
	Color3.fromRGB(255, 96, 140),
	Color3.fromRGB(150, 240, 96),
	Color3.fromRGB(202, 150, 255),
}

export type Reward = { Tile: DesignKit.Tile, Scale: UIScale, Icon: ImageLabel, Count: TextLabel, Name: TextLabel }
export type Boss = {
	Frame: Frame,
	Face: ImageLabel,
	Name: TextLabel,
	Tag: Frame,
	Bar: DesignKit.Bar,
}
export type Result = {
	Root: Frame,
	Backdrop: Frame,
	Rays: ImageLabel,
	Confetti: { Frame },
	Title: TextLabel,
	TitleScale: UIScale,
	Info: TextLabel,
	Stage: TeamStage.Stage,
	StageFrame: Frame,
	Stats: { { Frame: Frame, Value: TextLabel } }, -- süre, öldürme, seviye
	RewardTitle: TextLabel,
	Rewards: { Reward },
	Unlocked: Frame,
	UnlockedLabel: TextLabel,
	UnlockedFace: ImageLabel,
	Revive: TextButton,
	Return: TextButton,
	Note: TextLabel,
}
export type Down = {
	Root: Frame,
	Title: TextLabel,
	Dead: TextLabel,
	Watching: TextLabel,
	Previous: TextButton,
	Next: TextButton,
	Revive: TextButton,
}
export type View = { Gui: ScreenGui, Boss: Boss, Down: Down, Result: Result, Stun: TextLabel }

local function glyph(parent: Instance, key: string, x: number, y: number, w: number, h: number?): ImageLabel
	local object = image(parent, key, x, y, w, h)
	object.BackgroundTransparency = 1
	object.ScaleType = Enum.ScaleType.Fit
	return object
end

local function buildBoss(kit: DesignKit.Kit, screen: ScreenGui): Boss
	local boss = frame(
		kit.group(screen, "BossGroup", "Center", 960, 160, at(600, 110, 0.75), at(259, 54, 0.34)),
		"BossFrame",
		0,
		0,
		960,
		160
	)
	boss.Visible = false
	local bar = kit.bar(boss, "BossBarFrame", 90, 76, 866, 56, "Red", "BossFillFrame")
	bar.Label.Name = "BossHealthLabel"
	local face = frame(boss, "FaceFrame", 0, 10, 140, 140)
	face.BackgroundColor3 = WHITE
	face.BackgroundTransparency = 0
	face.ZIndex = 4
	local tone = DesignKit.TILE_COLORS.Red
	make("UIGradient", { Color = ColorSequence.new(tone.Top, tone.Bottom), Rotation = 90 }, face)
	kit.border(face, BLOOD, 6, 70)
	local ring = frame(face, "RingFrame", 3, 3, 134, 134)
	kit.border(ring, Color3.fromRGB(255, 207, 77), 5, 67)
	ring.ZIndex = 3
	local picture = image(face, "ui_boss_stone_golem", 6, 6, 128)
	picture.Name = "FaceImage"
	picture.BackgroundTransparency = 1
	picture.ScaleType = Enum.ScaleType.Crop
	picture.ZIndex = 2
	make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, picture)
	local name = kit.text(boss, "BossNameLabel", 158, 46, 38, { Align = "Left", Width = 620, Ink = BLOOD })
	local tag, label = kit.tag(boss, "MainTagFrame", "Gold", 806, 26, 146, 42, 20)
	tag.Rotation = 4
	UiBuild.setText(label, "UI.Boss.MainTag")
	return { Frame = boss, Face = picture, Name = name, Tag = tag, Bar = bar }
end

local function buildDown(kit: DesignKit.Kit, screen: ScreenGui): Down
	local root = make("Frame", {
		Name = "SpectateFrame",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
	}, screen) :: Frame
	local shade = image(root, "ui_run_vignette", 0, 0, 0)
	shade.Name = "ShadeImage"
	shade.AnchorPoint = Vector2.new(0.5, 0.5)
	shade.Position = UDim2.fromScale(0.5, 0.5)
	shade.Size = UDim2.new(1, 160, 1, 160)
	shade.ImageColor3 = Color3.fromRGB(150, 10, 44)
	shade.BackgroundTransparency = 1
	local panel = kit.group(root, "PanelFrame", "Center", 1920, 1080, FULL_PC, FULL_PHONE)
	local title = kit.text(panel, "TitleLabel", 960, 410, 112, { Width = 1200, Ink = BLOOD, Phone = 130 })
	local dead = kit.text(panel, "DeadLabel", 960, 508, 30, { Width = 1200, Ink = BLOOD, Phone = 46 })
	local watching = frame(panel, "WatchingFrame", 690, 762, 540, 76)
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 14),
	}, watching)
	glyph(watching, "ui_run_eye", 0, 0, 46)
	local label = kit.text(watching, "WatchingLabel", 0, 0, 34, { Flow = true, Ink = NIGHT, Phone = 46 })
	label.LayoutOrder = 2
	local previous = kit.gloss(panel, "PrevButton", "Blue", 584, 758, 88, 84, 40, "ui_run_next", true)
	local after = kit.gloss(panel, "NextButton", "Blue", 1248, 758, 88, 84, 40, "ui_run_next", true)
	for _, button in { previous, after } do
		(button:FindFirstChild("TitleLabel", true) :: TextLabel).Visible = false
	end
	(previous:FindFirstChild("IconImage", true) :: ImageLabel).Rotation = 180
	local revive = kit.gloss(panel, "ReviveButton", "Green", 740, 882, 440, 112, 46, "ui_i_soul")
	return {
		Root = root,
		Title = title,
		Dead = dead,
		Watching = label,
		Previous = previous,
		Next = after,
		Revive = revive,
	}
end

local STATS = {
	{ Key = "UI.Run.TimeTitle", Image = "ui_run_time" },
	{ Key = "UI.Run.KillsTitle", Image = "ui_run_kills" },
	{ Key = "UI.Run.LevelTitle", Image = "ui_run_medal" },
}

local function buildResult(kit: DesignKit.Kit, screen: ScreenGui): Result
	local text = kit.text
	local root = make("Frame", {
		Name = "ResultFrame",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		ZIndex = 5,
	}, screen) :: Frame
	local backdrop = make("Frame", {
		Name = "Backdrop",
		Active = true,
		BackgroundColor3 = NIGHT,
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(-200, -200),
		Size = UDim2.new(1, 400, 1, 400),
	}, root) :: Frame
	local panel = kit.group(root, "PanelFrame", "Center", 1920, 1080, FULL_PC, FULL_PHONE)
	local rays = image(panel, "ui_fx_burst_soft", 960, 480, 2600)
	rays.AnchorPoint = Vector2.new(0.5, 0.5)
	rays.BackgroundTransparency = 1
	local confetti: { Frame } = {}
	for index = 1, RunView.CONFETTI do
		local piece = frame(panel, "ConfettiFrame", 0, 0, 14 + index % 3 * 5, 12)
		piece.AnchorPoint = Vector2.new(0.5, 0.5)
		piece.BackgroundColor3 = CONFETTI[index % #CONFETTI + 1]
		piece.BackgroundTransparency = 0
		piece.ZIndex = 2
		make("UICorner", { CornerRadius = UDim.new(0, 3) }, piece)
		confetti[index] = piece
	end
	local title = text(panel, "ResultTitleLabel", 960, 130, 140, { Width = 1700, Ink = BLOOD })
	local info = text(panel, "InfoLabel", 960, 246, 30, { Width = 1500, Ink = NIGHT })
	-- Takım sahnesi solda; sahnenin ölçüleri oda ekranınınki, küçültülmüş.
	local stageFrame = frame(panel, "StageFrame", -318, 74, 1920, 1080)
	stageFrame.ZIndex = 3
	make("UIScale", { Scale = 0.82 }, stageFrame)
	local stage = TeamStage.new(kit, stageFrame, TeamStage.SEATS)

	local stats = {}
	for index, stat in STATS do
		local box = kit.slate(panel, `Stat_{index}`, 0, 0, 286, 118, 26)
		box.BackgroundColor3 = NIGHT
		box.BackgroundTransparency = 0.2
		box.ZIndex = 4
		kit.border(box, DesignKit.INK, 4, 26).Transparency = 0.4
		glyph(box, stat.Image, 20, 21, 76)
		local caption =
			text(box, "NameLabel", 112, 36, 21, { Align = "Left", Width = 164, Clean = true, Color = DesignKit.LILAC })
		UiBuild.setText(caption, stat.Key)
		stats[index] = { Frame = box, Value = text(box, "ValueLabel", 112, 76, 40, { Align = "Left", Width = 164 }) }
	end
	local rewardTitle = text(panel, "RewardTitleLabel", 0, 0, 36, { Width = 400, Ink = NIGHT })
	rewardTitle.ZIndex = 4
	UiBuild.setText(rewardTitle, "UI.Run.RewardTitle")
	local rewards = {}
	for index = 1, #Chests.Order() + 1 do
		local tile = kit.tile(panel, `Reward_{index}`, "Gold", 0, 0, 276, 210, 28)
		tile.Frame.AnchorPoint = Vector2.new(0.5, 0.5)
		tile.Frame.ZIndex = 4
		local icon = glyph(tile.Frame, "ui_i_gold", 73, -26, 130)
		icon.ZIndex = 4
		rewards[index] = {
			Tile = tile,
			Scale = make("UIScale", {}, tile.Frame) :: UIScale,
			Icon = icon,
			Count = text(tile.Frame, "CountLabel", 138, 126, 48, { Width = 250 }),
			Name = text(tile.Frame, "NameLabel", 138, 174, 24, { Width = 256 }),
		}
	end
	local unlocked = kit.tile(panel, "UnlockedFrame", "Orange", 180, 800, 584, 100, 24)
	unlocked.Dots.Visible = false
	unlocked.Frame.ZIndex = 5
	local face = glyph(unlocked.Frame, "ui_mode_hard", 6, -26, 150, 132)
	face.ZIndex = 4
	local unlockedLabel = text(
		unlocked.Frame,
		"UnlockedLabel",
		164,
		50,
		28,
		{ Align = "Left", Width = 404, Ink = DesignKit.TILE_COLORS.Orange.Ink }
	)
	local revive = kit.gloss(panel, "ResultReviveButton", "Purple", 562, 884, 392, 106, 42, "ui_i_soul")
	local back = kit.gloss(panel, "ReturnButton", "Green", 1160, 840, 426, 106, 44)
	revive.ZIndex, back.ZIndex = 5, 5
	local note = text(panel, "ReturnLabel", 1373, 988, 24, { Width = 900, Clean = true, Color = DesignKit.LILAC })
	note.ZIndex = 5
	return {
		Root = root,
		Backdrop = backdrop,
		Rays = rays,
		Confetti = confetti,
		Title = title,
		TitleScale = make("UIScale", {}, title) :: UIScale,
		Info = info,
		Stage = stage,
		StageFrame = stageFrame,
		Stats = stats,
		RewardTitle = rewardTitle,
		Rewards = rewards,
		Unlocked = unlocked.Frame,
		UnlockedLabel = unlockedLabel,
		UnlockedFace = face,
		Revive = revive,
		Return = back,
		Note = note,
	}
end

-- Sonuç yerleşimi: zaferde takım solda, ödüller sağda; yenilgide hepsi ortada. rewards: görünen ödül sayısı.
function RunView.layoutResult(result: Result, victory: boolean, rewards: number, pending: boolean)
	local tone = if victory then DesignKit.TILE_COLORS.Gold else DesignKit.TILE_COLORS.Red
	result.Title.TextColor3 = if victory then Color3.fromRGB(255, 226, 52) else WHITE
	result.Title.Position = UDim2.fromOffset(960, if victory then 130 else 184)
	local stroke = result.Title:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = if victory then Color3.fromRGB(122, 52, 0) else BLOOD
	end
	result.Info.Position = UDim2.fromOffset(960, if victory then 246 else 290)
	result.Rays.ImageColor3 = tone.Top
	result.Rays.ImageTransparency = if victory then 0.55 else 0.7
	result.Backdrop.BackgroundColor3 = if victory then NIGHT else Color3.fromRGB(60, 6, 44)
	result.StageFrame.Visible = victory
	for _, piece in result.Confetti do
		piece.Visible = victory
	end
	local left, middle = if victory then 936 else 515, if victory then 1373 else 960
	local top = if victory then 310 else 360
	for index, stat in result.Stats do
		stat.Frame.Position = UDim2.fromOffset(left + (index - 1) * 302, top)
	end
	result.RewardTitle.Position = UDim2.fromOffset(middle, top + 172)
	local scale = math.min(1, 900 / math.max(rewards * 296, 1))
	for index, reward in result.Rewards do
		reward.Tile.Frame.Position = UDim2.fromOffset(middle + (index - (rewards + 1) / 2) * 296 * scale, top + 352)
		reward.Tile.Frame:SetAttribute("FitScale", scale)
	end
	local y = if victory then 893 else 937
	result.Revive.Visible = pending
	result.Revive.Position = UDim2.fromOffset(middle - 214, y)
	result.Return.Position = UDim2.fromOffset(if pending then middle + 214 else middle, y)
	result.Return.Size = UDim2.fromOffset(426, 106)
	result.Note.Position = UDim2.fromOffset(middle, y + 88)
end

-- Başlık düşer, ödüller sırayla belirir.
local DROP = TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
function RunView.playResult(result: Result)
	result.TitleScale.Scale = 1.8
	TweenService:Create(result.TitleScale, DROP, { Scale = 1 }):Play()
	for index, reward in result.Rewards do
		local fit = tonumber(reward.Tile.Frame:GetAttribute("FitScale")) or 1
		reward.Scale.Scale = 0.001
		TweenService:Create(
			reward.Scale,
			TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0.35 + index * 0.14),
			{ Scale = fit }
		):Play()
	end
end

function RunView.build(parent: Instance): View
	local kit = DesignKit.new(1.18)
	local screen = make("ScreenGui", {
		Name = "RunGui",
		DisplayOrder = 5,
		Enabled = false,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}) :: ScreenGui
	local boss = buildBoss(kit, screen)
	local down = buildDown(kit, screen)
	local result = buildResult(kit, screen)
	-- Diriltme taşının mağaza ikonu.
	for _, product in Config.Shop.Products do
		if product.Key == Config.Shop.ReviveProduct then
			for _, target in { down.Revive, result.Revive } do
				UiBuild.setIcon(target, product.IconAssetId)
			end
		end
	end
	local stun = kit.group(screen, "StunGroup", "Center", 800, 60, at(660, 300, 0.75), at(254, 112, 0.42))
	local stunLabel =
		kit.text(stun, "StunLabel", 400, 30, 44, { Width = 800, Color = Color3.fromRGB(255, 226, 74), Phone = 50 })
	stunLabel.Visible = false
	screen.Parent = parent
	kit.follow(screen)
	return { Gui = screen, Boss = boss, Down = down, Result = result, Stun = stunLabel }
end

return RunView
