--!strict
-- Lobideki haftalık liderlik panoları (iş planı F4-2; Config/Leaderboard Boards): en uzun hayatta
-- kalma ve bir run'da en çok öldürme. Veri sunucudan gelir: ReplicatedStorage "Board_<Id>" (JSON
-- sıralar), "BoardWeekEnd" (haftanın bittiği an, UTC sn) ve oyuncunun "BoardBest_<Id>" niteliği.
-- Her pano Workspace.Lobby.<BoardName> parçasının ön yüzüne çizilir (SurfaceGui PlayerGui'de,
-- Adornee = pano).
--   <GuiName> > TitleLabel, RowsFrame > Row_1..Row_N (RankLabel, NameLabel, ValueLabel),
--               EmptyLabel, YouLabel, ResetLabel
-- Kişi 3'ün şablonu assets/UI/<GuiName> varsa (SurfaceGui) o kopyalanır; eksik parçada yer tutucu.
-- Eski şablonlardaki WaveLabel da ValueLabel yerine kabul edilir.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local Types = require(ReplicatedStorage.Shared.Types)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)

local SETTINGS = Config.Leaderboard
local localPlayer = Players.LocalPlayer
local label = UiBuild.label
local make = UiBuild.make

local LeaderboardController = {}

type Row = { Frame: GuiObject, Rank: TextLabel, Name: TextLabel, Value: TextLabel }

type Panel = {
	Board: Types.LeaderboardBoard,
	Rows: { Row },
	You: TextLabel,
	Reset: TextLabel,
	Empty: TextLabel,
}

local panels: { Panel } = {}

local function buildPlaceholder(name: string): SurfaceGui
	local surface = make("SurfaceGui", {
		Name = name,
		Face = Enum.NormalId.Front,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = 40,
		LightInfluence = 0,
		ResetOnSpawn = false,
	}) :: SurfaceGui
	local back = make("Frame", {
		Name = "BackFrame",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(28, 22, 40),
	}, surface)
	make("UIPadding", {
		PaddingTop = UDim.new(0.04, 0),
		PaddingBottom = UDim.new(0.04, 0),
		PaddingLeft = UDim.new(0.05, 0),
		PaddingRight = UDim.new(0.05, 0),
	}, back)
	label("TitleLabel", back, {
		Size = UDim2.fromScale(1, 0.12),
		Font = Enum.Font.Bangers,
		TextColor3 = Color3.fromRGB(190, 150, 255),
	})
	local list = make("Frame", {
		Name = "RowsFrame",
		Position = UDim2.fromScale(0, 0.15),
		Size = UDim2.fromScale(1, 0.66),
		BackgroundTransparency = 1,
	}, back)
	make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, list)
	for i = 1, SETTINGS.TopCount do
		local row = make("Frame", {
			Name = `Row_{i}`,
			LayoutOrder = i,
			Size = UDim2.fromScale(1, 1 / SETTINGS.TopCount),
			BackgroundTransparency = if i % 2 == 0 then 1 else 0.85,
			BackgroundColor3 = Color3.new(1, 1, 1),
		}, list)
		label("RankLabel", row, { Size = UDim2.fromScale(0.12, 0.8), Position = UDim2.fromScale(0, 0.1) })
		label("NameLabel", row, {
			Position = UDim2.fromScale(0.14, 0.1),
			Size = UDim2.fromScale(0.6, 0.8),
			TextXAlignment = Enum.TextXAlignment.Left,
			Font = Enum.Font.Gotham,
		})
		label("ValueLabel", row, {
			Position = UDim2.fromScale(0.76, 0.1),
			Size = UDim2.fromScale(0.24, 0.8),
			TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = Color3.fromRGB(255, 215, 90),
		})
	end
	label("EmptyLabel", list, {
		Size = UDim2.fromScale(1, 0.12),
		LayoutOrder = 0,
		Font = Enum.Font.Gotham,
		TextColor3 = Color3.fromRGB(190, 190, 210),
	})
	label("YouLabel", back, {
		Position = UDim2.fromScale(0, 0.83),
		Size = UDim2.fromScale(1, 0.08),
		TextColor3 = Color3.fromRGB(120, 230, 160),
	})
	label("ResetLabel", back, {
		Position = UDim2.fromScale(0, 0.92),
		Size = UDim2.fromScale(1, 0.07),
		Font = Enum.Font.Gotham,
		TextColor3 = Color3.fromRGB(190, 190, 210),
	})
	return surface
end

local function create(name: string): SurfaceGui
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local ui = assets and assets:FindFirstChild("UI")
	local template = ui and ui:FindFirstChild(name)
	if template and template:IsA("SurfaceGui") then
		local clone = template:Clone()
		local needed = { "TitleLabel", "RowsFrame", "YouLabel", "ResetLabel", "EmptyLabel" }
		local ok = true
		for _, part in needed do
			if clone:FindFirstChild(part, true) == nil then
				warn(`[UI] {name}: {part} yok, yer tutucu kullanılıyor`)
				ok = false
			end
		end
		if ok then
			clone.ResetOnSpawn = false
			UiBuild.capsFonts(clone)
			return clone
		end
	end
	return buildPlaceholder(name)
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
			row.Rank.Text = `#{entry.Rank}`
			row.Name.Text = tostring(entry.Name)
			row.Value.Text = Text.Format(board.ValueKey, entry.Value)
			local mine = entry.UserId == localPlayer.UserId
			row.Name.TextColor3 = if mine then Color3.fromRGB(120, 230, 160) else Color3.new(1, 1, 1)
		end
	end
	panel.Empty.Visible = #entries == 0
	local best = localPlayer:GetAttribute(`BoardBest_{board.Id}`)
	panel.You.Text = if type(best) == "number" then Text.Format(board.YouKey, best) else Text.Get(board.YouNoneKey)
	panel.Reset.Text = formatReset()
end

local function render()
	for _, panel in panels do
		renderPanel(panel)
	end
end

local function attach(board: Types.LeaderboardBoard, part: BasePart)
	local surface = create(board.GuiName)
	surface.Adornee = part
	local title = surface:FindFirstChild("TitleLabel", true) :: TextLabel
	UiBuild.setText(title, board.TitleKey)
	local empty = surface:FindFirstChild("EmptyLabel", true) :: TextLabel
	UiBuild.setText(empty, board.EmptyKey)
	local rows: { Row } = {}
	local list = surface:FindFirstChild("RowsFrame", true) :: Instance
	for i = 1, SETTINGS.TopCount do
		local frame = list:FindFirstChild(`Row_{i}`)
		if frame and frame:IsA("GuiObject") then
			local value = frame:FindFirstChild("ValueLabel", true) or frame:FindFirstChild("WaveLabel", true)
			table.insert(rows, {
				Frame = frame,
				Rank = frame:FindFirstChild("RankLabel", true) :: TextLabel,
				Name = frame:FindFirstChild("NameLabel", true) :: TextLabel,
				Value = value :: TextLabel,
			})
		end
	end
	local panel: Panel = {
		Board = board,
		Rows = rows,
		You = surface:FindFirstChild("YouLabel", true) :: TextLabel,
		Reset = surface:FindFirstChild("ResetLabel", true) :: TextLabel,
		Empty = empty,
	}
	surface.Parent = localPlayer:WaitForChild("PlayerGui")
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
