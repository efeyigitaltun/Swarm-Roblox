--!strict
-- Lobideki haftalık liderlik panoları (iş planı F4-2; Config/Leaderboard Boards): en uzun hayatta
-- kalma ve bir run'da en çok öldürme. Veri sunucudan gelir: ReplicatedStorage "Board_<Id>" (JSON
-- sıralar), "BoardWeekEnd" (haftanın bittiği an, UTC sn) ve oyuncunun "BoardBest_<Id>" niteliği.
-- Her pano Workspace.Lobby.<BoardName> parçasının ön yüzüne çizilir (SurfaceGui PlayerGui'de,
-- Adornee = pano).
--   <GuiName> > TitleLabel, Row_1..Row_N (RankLabel, NameLabel, ValueLabel), EmptyLabel, YouLabel, ResetLabel
-- Tasarım 1400x930 pikseldir; tuval panonun oranına göre büyür, tablo ortada kalır.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local Types = require(ReplicatedStorage.Shared.Types)
local DesignKit = require(script.Parent.Parent.Util.DesignKit)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)

local SETTINGS = Config.Leaderboard
local localPlayer = Players.LocalPlayer
local make = UiBuild.make

local LeaderboardController = {}

type Row = { Frame: Frame, Rank: TextLabel, Name: TextLabel, Value: TextLabel }

type Panel = {
	Surface: SurfaceGui,
	Board: Types.LeaderboardBoard,
	Rows: { Row },
	You: TextLabel,
	Reset: TextLabel,
	Empty: TextLabel,
}

local panels: { Panel } = {}

local WIDTH, HEIGHT = 1400, 930 -- tasarım pikseli
local ROW_W, ROW_H, ROW_STEP = 654, 100, 116
local ROWS_PER_COLUMN = 5
local TOP_COLORS = { "Gold", "Grey", "Orange" } -- ilk üç sıranın rengi

local function build(board: Types.LeaderboardBoard, part: BasePart): Panel
	local kit = DesignKit.new()
	local ratio = part.Size.X / math.max(part.Size.Y, 0.1)
	local canvas = if ratio > WIDTH / HEIGHT
		then Vector2.new(HEIGHT * ratio, HEIGHT)
		else Vector2.new(WIDTH, WIDTH / ratio)
	local surface = make("SurfaceGui", {
		Name = board.GuiName,
		Adornee = part,
		Face = Enum.NormalId.Front,
		SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
		CanvasSize = canvas,
		LightInfluence = 0,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}) :: SurfaceGui
	-- Panonun tamamı: mor geçiş ve ışınlar.
	local back = DesignKit.frame(surface, "BackFrame", 0, 0, canvas.X, canvas.Y)
	back.BackgroundTransparency = 0
	back.BackgroundColor3 = Color3.new(1, 1, 1)
	make("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(Color3.fromRGB(122, 74, 238), Color3.fromRGB(52, 22, 130)),
	}, back)
	local rays = DesignKit.image(back, "ui_fx_burst_soft", 0, 0, canvas.X, canvas.Y)
	rays.BackgroundTransparency = 1
	rays.ImageTransparency = 0.8
	rays.ScaleType = Enum.ScaleType.Crop
	local root = DesignKit.frame(surface, "RootFrame", (canvas.X - WIDTH) / 2, (canvas.Y - HEIGHT) / 2, WIDTH, HEIGHT)
	local title = kit.text(root, "TitleLabel", WIDTH / 2, 96, 76, { Width = 1240, Ink = Color3.fromRGB(44, 11, 108) })
	UiBuild.setText(title, board.TitleKey)
	local rows: { Row } = {}
	for index = 1, SETTINGS.TopCount do
		local column, line = (index - 1) // ROWS_PER_COLUMN, (index - 1) % ROWS_PER_COLUMN
		local row =
			DesignKit.frame(root, `Row_{index}`, 36 + column * (ROW_W + 20), 196 + line * ROW_STEP, ROW_W, ROW_H)
		local color = TOP_COLORS[index]
		if color then
			kit.tile(row, "TileFrame", color, 0, 0, ROW_W, ROW_H, 24).Dots.Visible = false
		else
			kit.slate(row, "BackFrame", 0, 0, ROW_W, ROW_H, 24).BackgroundTransparency = 0.5
		end
		local ink = if color then DesignKit.TILE_COLORS[color].Ink else nil
		if index == 1 then
			local crown = DesignKit.image(row, "ui_i_crown", 88, 12, 74)
			crown.BackgroundTransparency = 1
			crown.ZIndex = 3
		end
		local nameX = if index == 1 then 174 else 100
		table.insert(rows, {
			Frame = row,
			Rank = kit.text(row, "RankLabel", 50, 50, 46, {
				Width = 80,
				Ink = ink,
				Color = if color then nil else DesignKit.LILAC,
			}),
			Name = kit.text(row, "NameLabel", nameX, 49, 38, { Align = "Left", Width = 400 - nameX, Ink = ink }),
			Value = kit.text(row, "ValueLabel", ROW_W - 26, 49, 36, {
				Align = "Right",
				Width = 220,
				Ink = ink,
				Color = DesignKit.YELLOW,
			}),
		})
	end
	local empty = kit.text(root, "EmptyLabel", WIDTH / 2, 460, 42, { Width = 1200, Color = DesignKit.LILAC })
	UiBuild.setText(empty, board.EmptyKey)
	return {
		Surface = surface,
		Board = board,
		Rows = rows,
		Empty = empty,
		You = kit.text(root, "YouLabel", WIDTH / 2, 806, 38, { Width = 1200, Color = DesignKit.GREEN }),
		Reset = kit.text(
			root,
			"ResetLabel",
			WIDTH / 2,
			866,
			30,
			{ Width = 1000, Color = DesignKit.LILAC, Clean = true }
		),
	}
end

local function formatReset(): string
	local endAt = tonumber(ReplicatedStorage:GetAttribute("BoardWeekEnd")) or 0
	local left = math.max(math.floor(endAt - workspace:GetServerTimeNow()), 0)
	return Text.Format("UI.Board.Reset", left // 86400, (left % 86400) // 3600, (left % 3600) // 60)
end

local function renderPanel(panel: Panel)
	local board = panel.Board
	local raw = ReplicatedStorage:GetAttribute(`Board_{board.Id}`)
	local ok, decoded = pcall(function()
		return HttpService:JSONDecode(if type(raw) == "string" then raw else "[]")
	end)
	local entries = if ok and type(decoded) == "table" then decoded else {}
	for i, row in panel.Rows do
		local entry = entries[i]
		row.Frame.Visible = entry ~= nil
		if entry then
			row.Rank.Text = tostring(entry.Rank)
			row.Name.Text = tostring(entry.Name)
			row.Value.Text = Text.Format(board.ValueKey, DesignKit.number(tonumber(entry.Value) or 0))
			local mine = entry.UserId == localPlayer.UserId
			row.Name.TextColor3 = if mine then DesignKit.GREEN else Color3.new(1, 1, 1)
		end
	end
	panel.Empty.Visible = #entries == 0
	local best = localPlayer:GetAttribute(`BoardBest_{board.Id}`)
	panel.You.Text = if type(best) == "number"
		then Text.Format(board.YouKey, DesignKit.number(best))
		else Text.Get(board.YouNoneKey)
	panel.Reset.Text = formatReset()
end

local function render()
	for _, panel in panels do
		renderPanel(panel)
	end
end

local function attach(board: Types.LeaderboardBoard, part: BasePart)
	local panel = build(board, part)
	panel.Surface.Parent = localPlayer:WaitForChild("PlayerGui")
	table.insert(panels, panel)
	renderPanel(panel)
end

function LeaderboardController:Init()
	Text.OnChanged(render)
end

function LeaderboardController:Start()
	for _, board in SETTINGS.Boards do
		task.spawn(function()
			local lobby = workspace:WaitForChild("Lobby", 30)
			local part = lobby and lobby:WaitForChild(board.BoardName, 30)
			if part and part:IsA("BasePart") then
				attach(board, part)
			elseif part ~= nil then
				warn(`[UI] Lobby.{board.BoardName} bir BasePart olmalı`)
			end -- yoksa: run sunucusu ya da panosuz harita
		end)
		ReplicatedStorage:GetAttributeChangedSignal(`Board_{board.Id}`):Connect(render)
		localPlayer:GetAttributeChangedSignal(`BoardBest_{board.Id}`):Connect(render)
	end
	ReplicatedStorage:GetAttributeChangedSignal("BoardWeekEnd"):Connect(render)
	-- Sıfırlamaya kalan süre: yarım dakikada bir.
	task.spawn(function()
		while true do
			task.wait(30)
			local text = formatReset()
			for _, panel in panels do
				panel.Reset.Text = text
			end
		end
	end)
end

return LeaderboardController
