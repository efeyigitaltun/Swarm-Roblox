--!strict
-- Oda ekranının parçalarını kurar (RoomGui > RoomFrame > ScreenFrame): arkada seçilen harita, ortada oyuncular
-- (TeamStage), solda harita kartları, sağda bosslar, altta zorluklar ve Başlat; geri sayım ve gidiş geçişi.
-- Mantık RoomController'da, yardımcılar Util/DesignKit.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local DesignKit = require(script.Parent.DesignKit)
local TeamStage = require(script.Parent.TeamStage)
local UiBuild = require(script.Parent.UiBuild)

local make = UiBuild.make
local kit = DesignKit.new(1.18)
local text, frame, image = kit.text, DesignKit.frame, DesignKit.image
local WHITE = Color3.new(1, 1, 1)
local NIGHT = Color3.fromRGB(44, 14, 110)

local RoomView = {}

RoomView.BOSSES = 3
RoomView.MOTES = 18 -- havada süzülen parçacık
-- Harita görselleri (Config/UiImages anahtarı); olmayan harita düz mor zemin gösterir.
RoomView.MAP_IMAGES = {
	map_endless_keep = "ui_room_castle",
	map_moonlit_shrine = "ui_room_shrine",
} :: { [string]: string }
RoomView.MODE_COLORS = { Easy = "Green", Normal = "Blue", Hard = "Orange", Insane = "Red" } :: { [string]: string }
local MODE_W, MODE_H, MODE_STEP = 206, 118, 224

export type MapCard = {
	Id: string,
	NameKey: string,
	Button: TextButton,
	Name: TextLabel,
	Select: Frame,
	Check: ImageLabel,
}
export type ModeCard = {
	Mode: Types.DifficultyMode,
	Button: TextButton,
	Tile: DesignKit.Tile,
	Face: ImageLabel,
	Title: TextLabel,
	Select: Frame,
	Lock: ImageLabel,
	Gold: Frame,
	GoldLabel: TextLabel,
	LockTag: Frame,
	LockLabel: TextLabel,
}
export type BossCard = { Tile: DesignKit.Tile, Face: ImageLabel, Name: TextLabel, Tag: Frame, TagLabel: TextLabel }
export type View = {
	Screen: DesignKit.Screen,
	Scenes: { [string]: ImageLabel },
	Danger: ImageLabel,
	Motes: { ImageLabel },
	Stage: TeamStage.Stage,
	Choices: Frame, -- geri sayımda gizlenen parçalar
	MapName: TextLabel,
	Seats: TextLabel,
	Maps: { MapCard },
	Modes: { ModeCard },
	BossTitle: TextLabel,
	Bosses: { BossCard },
	Start: TextButton,
	StartNote: TextLabel,
	Counting: Frame,
	Number: TextLabel,
	NumberScale: UIScale,
	CountingNote: TextLabel, -- harita ve zorluk (odaya sonradan girenler seçimi görmemiştir)
	Cancel: TextButton, -- sadece sahipte
	Leave: Frame,
	Wheel: Frame,
	WheelScale: UIScale,
	LeaveLabel: TextLabel,
}

local function press(parent: Instance, name: string, x: number, y: number, w: number, h: number): TextButton
	local button = make("TextButton", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(x + w / 2, y + h / 2),
		Size = UDim2.fromOffset(w, h),
		Text = "",
	}, parent) :: TextButton
	DesignKit.hover(button)
	return button
end

local function outline(parent: Instance, w: number, h: number, radius: number, color: Color3): Frame
	local select = frame(parent, "SelectFrame", -9, -9, w + 18, h + 18)
	kit.border(select, color, 6, radius)
	select.ZIndex = 4
	select.Visible = false
	return select
end

local function glyph(parent: Instance, key: string, x: number, y: number, w: number, h: number?): ImageLabel
	local object = image(parent, key, x, y, w, h)
	object.BackgroundTransparency = 1
	object.ScaleType = Enum.ScaleType.Fit
	return object
end

-- Arka plandaki harita: ekranı tamamen kaplar (üst çubuğun altına da girer).
local function buildScene(root: Frame, view: any)
	local back = make("Frame", {
		Name = "SceneFrame",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.fromRGB(70, 34, 160),
		BorderSizePixel = 0,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, 180, 1, 180),
		ZIndex = 1,
	}, root) :: Frame
	view.Scenes = {}
	for _, map in Config.Maps.Maps do
		local key = RoomView.MAP_IMAGES[map.Id]
		if key then
			local scene = image(back, key, 0, 0, 0)
			scene.Name = `Scene_{map.Id}`
			scene.AnchorPoint = Vector2.new(0.5, 0.5)
			scene.Position = UDim2.fromScale(0.5, 0.5)
			scene.Size = UDim2.fromScale(1.06, 1.06)
			scene.ScaleType = Enum.ScaleType.Crop
			scene.ImageTransparency = 1
			scene.BackgroundTransparency = 1
			view.Scenes[map.Id] = scene
		end
	end
	local function shade(name: string, rotation: number, points: { { number } })
		local object = make("Frame", {
			Name = name,
			BackgroundColor3 = NIGHT,
			BorderSizePixel = 0,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 3,
		}, back)
		local keys = {}
		for index, point in points do
			keys[index] = NumberSequenceKeypoint.new(point[1], point[2])
		end
		make("UIGradient", { Rotation = rotation, Transparency = NumberSequence.new(keys) }, object)
	end
	shade("ShadeY", 90, { { 0, 0.45 }, { 0.24, 1 }, { 0.52, 1 }, { 0.74, 0.62 }, { 1, 0.12 } })
	shade("ShadeX", 0, { { 0, 0.42 }, { 0.26, 1 }, { 0.76, 1 }, { 1, 0.46 } })
	local danger = image(back, "ui_run_vignette", 0, 0, 0)
	danger.Name = "DangerImage"
	danger.Size = UDim2.fromScale(1, 1)
	danger.ImageColor3 = Color3.fromRGB(255, 40, 60)
	danger.ImageTransparency = 1
	danger.BackgroundTransparency = 1
	danger.ZIndex = 4
	view.Danger = danger
end

local function buildMaps(choices: Frame, view: any)
	view.Maps = {}
	for index, map in Config.Maps.Maps do
		local button = press(choices, `Map_{map.Id}`, 90, 176 + (index - 1) * 318, 330, 270)
		local tile = kit.tile(button, "TileFrame", "Purple", 0, 0, 330, 270, 24)
		tile.Dots.Visible = false
		local key = RoomView.MAP_IMAGES[map.Id]
		if key then
			local picture = image(tile.Frame, key, 0, 0, 330, 270)
			picture.ScaleType = Enum.ScaleType.Crop
			make("UICorner", { CornerRadius = UDim.new(0, 24) }, picture)
		end
		local dark = frame(tile.Frame, "DarkFrame", 0, 130, 330, 140)
		dark.BackgroundColor3 = Color3.fromRGB(28, 16, 64)
		dark.BackgroundTransparency = 0
		dark.ZIndex = 2
		make("UICorner", { CornerRadius = UDim.new(0, 24) }, dark)
		make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0.15) }, dark)
		tile.Edge.ZIndex = 3
		local check = glyph(button, "ui_i_tick", 288, -16, 56)
		check.ZIndex = 6
		view.Maps[index] = {
			Id = map.Id,
			NameKey = map.NameKey,
			Button = button,
			Name = text(tile.Frame, "NameLabel", 18, 236, 29, { Align = "Left", Width = 296 }),
			Select = outline(button, 330, 270, 32, DesignKit.ACTIVE),
			Check = check,
		}
	end
end

local function buildBosses(choices: Frame, view: any)
	view.BossTitle = text(choices, "BossTitleLabel", 1542, 162, 21, { Align = "Left", Width = 280, Clean = true })
	view.Bosses = {}
	for index = 1, RoomView.BOSSES do
		local tile = kit.tile(choices, `Boss_{index}`, "Blue", 1542, 192 + (index - 1) * 130, 288, 100, 18)
		tile.Dots.Visible = false
		local face = glyph(tile.Frame, "ui_boss_stone_golem", 6, -20, 108, 120)
		face.ZIndex = 4
		face.ScaleType = Enum.ScaleType.Crop
		make("UICorner", { CornerRadius = UDim.new(0, 16) }, face)
		local tag, tagLabel = kit.tag(tile.Frame, "MainTagFrame", "Gold", 186, -20, 116, 32, 15)
		tag.Rotation = 4
		view.Bosses[index] = {
			Tile = tile,
			Face = face,
			Name = text(tile.Frame, "NameLabel", 120, 50, 20, { Align = "Left", Width = 160 }),
			Tag = tag,
			TagLabel = tagLabel,
		}
	end
end

local function buildModes(choices: Frame, view: any)
	view.Modes = {}
	for index, mode in Config.Difficulty.Modes do
		local color = RoomView.MODE_COLORS[mode.Id] or "Purple"
		local ink = DesignKit.TILE_COLORS[color].Ink
		local button = press(choices, `Difficulty_{mode.Id}`, 90 + (index - 1) * MODE_STEP, 902, MODE_W, MODE_H)
		local tile = kit.tile(button, "TileFrame", color, 0, 0, MODE_W, MODE_H, 24)
		local face = glyph(button, `ui_mode_{string.lower(mode.Id)}`, MODE_W / 2 - 77, -56, 154, 134)
		face.ZIndex = 5
		local lock = glyph(button, "ui_i_padlock_gold", MODE_W / 2 - 28, -20, 56)
		lock.ZIndex = 6
		local title = text(button, "NameLabel", MODE_W / 2, 80, 31, { Width = MODE_W - 16, Ink = ink })
		title.ZIndex = 7
		local gold, goldLabel = kit.tag(button, "GoldFrame", "Gold", MODE_W / 2 - 50, 101, 100, 36, 20)
		gold.ZIndex = 7
		goldLabel.Position = UDim2.fromOffset(62, 18)
		goldLabel.Size = UDim2.fromOffset(62, 25)
		glyph(gold, "ui_i_gold", 7, 4, 28).ZIndex = 3
		local lockTag, lockLabel = kit.tag(button, "LockFrame", "Grey", 8, 101, MODE_W - 16, 34, 15)
		lockTag.ZIndex = 7
		view.Modes[index] = {
			Mode = mode,
			Button = button,
			Tile = tile,
			Face = face,
			Title = title,
			Select = outline(button, MODE_W, MODE_H, 32, WHITE),
			Lock = lock,
			Gold = gold,
			GoldLabel = goldLabel,
			LockTag = lockTag,
			LockLabel = lockLabel,
		}
	end
end

-- Run'a giderken dönen renkli çark ekranı kaplar.
local function buildLeave(root: Frame, view: any)
	local leave = make("Frame", {
		Name = "LeaveFrame",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		ZIndex = 20,
	}, root) :: Frame
	local wheel = make("Frame", {
		Name = "WheelFrame",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.fromRGB(122, 84, 255),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1.4, 1.4),
		SizeConstraint = Enum.SizeConstraint.RelativeXX,
	}, leave) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, wheel)
	make("UIStroke", { Color = WHITE, Thickness = 22 }, wheel)
	local rays = image(wheel, "ui_fx_burst", 0, 0, 0)
	rays.Size = UDim2.fromScale(1, 1)
	rays.ImageColor3 = Color3.fromRGB(208, 160, 255)
	rays.ImageTransparency = 0.2
	rays.BackgroundTransparency = 1
	make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, rays)
	view.Leave, view.Wheel = leave, wheel
	view.WheelScale = make("UIScale", { Scale = 0 }, wheel)
end

function RoomView.build(screen: ScreenGui, onInvite: () -> ()): View
	local base = kit.screen(screen, "RoomFrame")
	local panel = base.Panel
	local view: any = { Screen = base }
	buildScene(base.Root, view)
	panel.ZIndex = 5
	view.Motes = {}
	for index = 1, RoomView.MOTES do
		local mote = glyph(panel, "ui_fx_disc", 0, 0, 8 + index % 4 * 4)
		mote.Name = "MoteImage"
		mote.ZIndex = 1
		view.Motes[index] = mote
	end
	view.Stage = TeamStage.new(kit, panel, onInvite)
	view.Stage.Parent.ZIndex = 2
	local choices = frame(panel, "ChoicesFrame", 0, 0, 1920, 1080)
	choices.ZIndex = 4
	view.Choices = choices
	view.MapName = text(choices, "MapNameLabel", 960, 84, 70, { Width = 960 })
	view.Seats = text(choices, "PlayersLabel", 960, 146, 23, { Width = 500 })
	buildMaps(choices, view)
	buildBosses(choices, view)
	buildModes(choices, view)
	view.Start = kit.gloss(choices, "RoomStartButton", "Green", 1386, 910, 444, 116, 50)
	local title = view.Start:FindFirstChild("TitleLabel") :: TextLabel
	title.Position = UDim2.fromOffset(222, 42)
	view.StartNote = text(view.Start, "NoteLabel", 222, 83, 18, { Width = 410, Ink = Color3.fromRGB(12, 74, 23) })

	local counting = frame(panel, "CountingFrame", 0, 0, 1920, 1080)
	counting.ZIndex = 6
	counting.Visible = false
	view.Counting = counting
	view.Number = text(counting, "NumberLabel", 960, 190, 220, {
		Width = 700,
		Color = Color3.fromRGB(255, 243, 107),
		Ink = Color3.fromRGB(44, 11, 108),
	})
	view.NumberScale = make("UIScale", {}, view.Number)
	view.CountingNote = text(counting, "CountingNoteLabel", 960, 52, 36, { Width = 1000 })
	view.Cancel = kit.gloss(counting, "CancelButton", "Red", 760, 928, 400, 96, 44)
	buildLeave(base.Root, view)
	kit.follow(screen)
	-- Gidiş yazısı çarkın üstünde.
	local note = frame(panel, "LeaveNoteFrame", 0, 0, 1920, 1080)
	note.ZIndex = 30
	view.LeaveLabel = text(note, "LeaveLabel", 960, 540, 78, { Width = 1300, Ink = Color3.fromRGB(44, 11, 108) })
	view.LeaveLabel.Visible = false
	return view :: View
end

return RoomView
