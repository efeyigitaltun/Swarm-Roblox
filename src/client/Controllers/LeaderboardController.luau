--!strict
-- Lobideki haftalık Endless Night panosu (iş planı F4-2). Veri sunucudan gelir:
-- ReplicatedStorage "EndlessBoard" (JSON sıralar), "EndlessWeekEnd" (haftanın bittiği an, UTC sn) ve
-- oyuncunun "EndlessBest" niteliği. Pano Workspace.Lobby.<Config.Leaderboard.BoardName> parçasının
-- ön yüzüne çizilir (SurfaceGui PlayerGui'de, Adornee = pano).
--   EndlessBoardGui > TitleLabel, RowsFrame > Row_1..Row_N (RankLabel, NameLabel, WaveLabel),
--                     YouLabel, ResetLabel
-- Kişi 3'ün şablonu assets/UI/EndlessBoardGui varsa (SurfaceGui) o kopyalanır; eksik parçada yer tutucu.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)

local SETTINGS = Config.Leaderboard
local localPlayer = Players.LocalPlayer
local label = UiBuild.label
local make = UiBuild.make

local LeaderboardController = {}

type Row = { Frame: GuiObject, Rank: TextLabel, Name: TextLabel, Wave: TextLabel }

local gui: SurfaceGui? = nil
local rows: { Row } = {}
local youLabel: TextLabel
local resetLabel: TextLabel
local emptyLabel: TextLabel

local function buildPlaceholder(): SurfaceGui
	local surface = make("SurfaceGui", {
		Name = "EndlessBoardGui",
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
		label("WaveLabel", row, {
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

local function create(): SurfaceGui
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local ui = assets and assets:FindFirstChild("UI")
	local template = ui and ui:FindFirstChild("EndlessBoardGui")
	if template and template:IsA("SurfaceGui") then
		local clone = template:Clone()
		local needed = { "TitleLabel", "RowsFrame", "YouLabel", "ResetLabel", "EmptyLabel" }
		local ok = true
		for _, name in needed do
			if clone:FindFirstChild(name, true) == nil then
				warn(`[UI] EndlessBoardGui: {name} yok, yer tutucu kullanılıyor`)
				ok = false
			end
		end
		if ok then
			clone.ResetOnSpawn = false
			UiBuild.capsFonts(clone)
			return clone
		end
	end
	return buildPlaceholder()
end

local function formatReset(): string
	local endAt = tonumber(ReplicatedStorage:GetAttribute("EndlessWeekEnd")) or 0
	local left = math.max(math.floor(endAt - workspace:GetServerTimeNow()), 0)
	return Text.Format("UI.Board.Reset", left // 86400, (left % 86400) // 3600, (left % 3600) // 60)
end

local function render()
	if gui == nil then
		return
	end
	local raw = ReplicatedStorage:GetAttribute("EndlessBoard")
	local ok, decoded = pcall(function()
		return HttpService:JSONDecode(if type(raw) == "string" then raw else "[]")
	end)
	local entries = if ok and type(decoded) == "table" then decoded else {}
	for i, row in rows do
		local entry = entries[i]
		row.Frame.Visible = entry ~= nil
		if entry then
			row.Rank.Text = `#{entry.Rank}`
			row.Name.Text = tostring(entry.Name)
			row.Wave.Text = Text.Format("UI.Board.Wave", entry.Wave)
			local mine = entry.UserId == localPlayer.UserId
			row.Name.TextColor3 = if mine then Color3.fromRGB(120, 230, 160) else Color3.new(1, 1, 1)
		end
	end
	emptyLabel.Visible = #entries == 0
	local best = localPlayer:GetAttribute("EndlessBest")
	youLabel.Text = if type(best) == "number" then Text.Format("UI.Board.You", best) else Text.Get("UI.Board.YouNone")
	resetLabel.Text = formatReset()
end

local function attach(board: BasePart)
	local surface = create()
	surface.Adornee = board
	local title = surface:FindFirstChild("TitleLabel", true) :: TextLabel
	UiBuild.setText(title, "UI.Board.Title")
	emptyLabel = surface:FindFirstChild("EmptyLabel", true) :: TextLabel
	UiBuild.setText(emptyLabel, "UI.Board.Empty")
	youLabel = surface:FindFirstChild("YouLabel", true) :: TextLabel
	resetLabel = surface:FindFirstChild("ResetLabel", true) :: TextLabel
	table.clear(rows)
	local list = surface:FindFirstChild("RowsFrame", true) :: Instance
	for i = 1, SETTINGS.TopCount do
		local frame = list:FindFirstChild(`Row_{i}`)
		if frame and frame:IsA("GuiObject") then
			table.insert(rows, {
				Frame = frame,
				Rank = frame:FindFirstChild("RankLabel", true) :: TextLabel,
				Name = frame:FindFirstChild("NameLabel", true) :: TextLabel,
				Wave = frame:FindFirstChild("WaveLabel", true) :: TextLabel,
			})
		end
	end
	surface.Parent = localPlayer:WaitForChild("PlayerGui")
	gui = surface
	render()
end

function LeaderboardController:Init()
	Text.OnChanged(render)
end

function LeaderboardController:Start()
	task.spawn(function()
		local lobby = workspace:WaitForChild("Lobby", 30)
		local board = lobby and lobby:WaitForChild(SETTINGS.BoardName, 30)
		if board and board:IsA("BasePart") then
			attach(board)
		elseif board == nil then
			return -- run sunucusu ya da panosuz harita
		else
			warn(`[UI] Lobby.{SETTINGS.BoardName} bir BasePart olmalı`)
		end
	end)
	ReplicatedStorage:GetAttributeChangedSignal("EndlessBoard"):Connect(render)
	ReplicatedStorage:GetAttributeChangedSignal("EndlessWeekEnd"):Connect(render)
	localPlayer:GetAttributeChangedSignal("EndlessBest"):Connect(render)
	-- Sıfırlamaya kalan süre: dakikada bir.
	task.spawn(function()
		while true do
			task.wait(30)
			if gui then
				resetLabel.Text = formatReset()
			end
		end
	end)
end

return LeaderboardController
