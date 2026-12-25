--!strict
-- Test paneli (lobide, sadece "Tester" niteliği olan oyuncuya görünür): bedava sandık, bilet, altın ve
-- Soul parçası ister, bütün zorluk modlarını açar; "Hata kaydı" sunucuların hata özetini gösterir (ErrorLogService).
-- Sunucu (TestService) yetkiyi kendisi kontrol eder. Geliştirici aracıdır,
-- Kişi 3'ün tasarım sözleşmesine girmez.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)

local TestController = {}

local localPlayer = Players.LocalPlayer :: Player
local gui: ScreenGui

local GRANTS = { "Chests", "Tickets", "Gold", "Shards", "Weapons", "ReviveStones", "Difficulties" }

-- Hata kaydı paneli.
local errorsFrame: Frame
local errorsLabel: TextLabel
local errorsScope = "Global"
local errorsState: any = nil

local function renderErrors()
	local state = errorsState
	if state == nil then
		errorsLabel.Text = Text.Get("UI.Errors.Loading")
		return
	end
	local list = if type(state[errorsScope]) == "table" then state[errorsScope] else {}
	local lines = {}
	for _, entry in list do
		table.insert(lines, Text.Format("UI.Errors.Row", entry.Count, entry.Kind, entry.Message, entry.Source))
	end
	local stats = state.Stats
	if errorsScope == "Local" and type(stats) == "table" and (stats.Overflow or 0) > 0 then
		table.insert(lines, Text.Format("UI.Errors.Overflow", stats.Overflow))
	end
	errorsLabel.Text = if #lines > 0 then table.concat(lines, "\n") else Text.Get("UI.Errors.Empty")
end

local function requestErrors()
	errorsState = nil
	renderErrors()
	Remotes.ErrorLogRequest:FireServer()
end

local function buildErrorsPanel()
	errorsFrame = UiBuild.make("Frame", {
		Name = "ErrorsFrame",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(640, 420),
		BackgroundColor3 = UiBuild.PANEL,
		BackgroundTransparency = 0.05,
		Visible = false,
	}, gui) :: Frame
	UiBuild.make("UICorner", { CornerRadius = UDim.new(0, 8) }, errorsFrame)
	UiBuild.fitPanel(errorsFrame)
	local title = UiBuild.label("TitleLabel", errorsFrame, {
		Position = UDim2.fromOffset(10, 8),
		Size = UDim2.new(1, -20, 0, 24),
	})
	UiBuild.setText(title, "UI.Errors.Title")
	local buttons = {
		{ Name = "GlobalButton", Key = "UI.Errors.Global", X = 10 },
		{ Name = "LocalButton", Key = "UI.Errors.Local", X = 160 },
		{ Name = "RefreshButton", Key = "UI.Errors.Refresh", X = 310 },
		{ Name = "CloseButton", Key = "UI.Gacha.Close", X = 520 },
	}
	for _, info in buttons do
		local created = UiBuild.button(info.Name, errorsFrame, "", {
			Position = UDim2.fromOffset(info.X, 38),
			Size = UDim2.fromOffset(info.Name == "CloseButton" and 110 or 140, 28),
		})
		UiBuild.setText(created, info.Key)
		created.Activated:Connect(function()
			if info.Name == "GlobalButton" then
				errorsScope = "Global"
				renderErrors()
			elseif info.Name == "LocalButton" then
				errorsScope = "Local"
				renderErrors()
			elseif info.Name == "RefreshButton" then
				requestErrors()
			else
				errorsFrame.Visible = false
			end
		end)
	end
	local scroll = UiBuild.make("ScrollingFrame", {
		Name = "ListFrame",
		Position = UDim2.fromOffset(10, 74),
		Size = UDim2.new(1, -20, 1, -84),
		BackgroundTransparency = 1,
		ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
	}, errorsFrame) :: ScrollingFrame
	errorsLabel = UiBuild.label("ErrorsLabel", scroll, {
		Size = UDim2.new(1, -10, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextScaled = false,
		TextSize = 14,
		Font = Enum.Font.Code,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	Remotes.ErrorLogState.OnClientEvent:Connect(function(payload: any)
		if type(payload) == "table" then
			errorsState = payload
			renderErrors()
		end
	end)
	Text.OnChanged(renderErrors)
end

local function update()
	-- Antrenman alanında gizlenir: telefonda silah seçme ekranıyla aynı yerde (alt orta).
	gui.Enabled = localPlayer:GetAttribute("Tester") == true
		and localPlayer:GetAttribute("InTraining") ~= true
		and ReplicatedStorage:GetAttribute("ServerRole") ~= "Run"
end

function TestController:Init()
	gui = UiBuild.make("ScreenGui", { Name = "TestGui", ResetOnSpawn = false, Enabled = false, DisplayOrder = -2 })
	local panel = UiBuild.make("Frame", {
		Name = "TestFrame",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 8, 1, -8),
		Size = UDim2.fromOffset(150, 30 + (#GRANTS + 1) * 30),
		BackgroundColor3 = UiBuild.PANEL,
		BackgroundTransparency = 0.2,
	}, gui) :: Frame
	UiBuild.make("UICorner", { CornerRadius = UDim.new(0, 8) }, panel)
	-- PC'de sol alt (sağda lobi menüsü var); telefonda sol alt joystick, sağ alt zıplama: alt ortaya küçülür.
	local scale = UiBuild.make("UIScale", {}, panel) :: UIScale
	UiBuild.onViewport(function(isPhone)
		panel.AnchorPoint = if isPhone then Vector2.new(0.5, 1) else Vector2.new(0, 1)
		panel.Position = if isPhone then UDim2.new(0.5, 0, 1, -4) else UDim2.new(0, 8, 0.845, -8) -- altın ve silah yuvalarının üstü
		scale.Scale = if isPhone then 0.7 else 1
	end)
	local title = UiBuild.label("TitleLabel", panel, {
		Position = UDim2.fromOffset(6, 4),
		Size = UDim2.new(1, -12, 0, 22),
	})
	UiBuild.setText(title, "UI.Test.Title")
	for i, kind in GRANTS do
		local grant = UiBuild.button(`{kind}Button`, panel, "", {
			Position = UDim2.fromOffset(6, 0 + i * 30),
			Size = UDim2.new(1, -12, 0, 26),
		})
		UiBuild.setText(grant, `UI.Test.{kind}`)
		grant.Activated:Connect(function()
			Remotes.TestGrant:FireServer(kind)
		end)
	end
	local errorsButton = UiBuild.button("ErrorsButton", panel, "", {
		Position = UDim2.fromOffset(6, (#GRANTS + 1) * 30),
		Size = UDim2.new(1, -12, 0, 26),
		BackgroundColor3 = Color3.fromRGB(150, 60, 60),
	})
	UiBuild.setText(errorsButton, "UI.Test.Errors")
	gui.Parent = localPlayer:WaitForChild("PlayerGui")
	buildErrorsPanel()
	errorsButton.Activated:Connect(function()
		errorsFrame.Visible = not errorsFrame.Visible
		if errorsFrame.Visible then
			requestErrors()
		end
	end)
	localPlayer:GetAttributeChangedSignal("Tester"):Connect(update)
	localPlayer:GetAttributeChangedSignal("InTraining"):Connect(update)
	ReplicatedStorage:GetAttributeChangedSignal("ServerRole"):Connect(update)
	update()
end

function TestController:Start() end

return TestController
