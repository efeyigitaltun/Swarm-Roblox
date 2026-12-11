--!strict
-- Test paneli (lobide, sadece "Tester" niteliği olan oyuncuya görünür): bedava sandık, bilet, altın ve
-- Soul parçası ister. Sunucu (TestService) yetkiyi kendisi kontrol eder. Geliştirici aracıdır,
-- Kişi 3'ün tasarım sözleşmesine girmez.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)

local TestController = {}

local localPlayer = Players.LocalPlayer :: Player
local gui: ScreenGui

local GRANTS = { "Chests", "Tickets", "Gold", "Shards", "ReviveStones" }

local function update()
	gui.Enabled = localPlayer:GetAttribute("Tester") == true and ReplicatedStorage:GetAttribute("ServerRole") ~= "Run"
end

function TestController:Init()
	gui = UiBuild.make("ScreenGui", { Name = "TestGui", ResetOnSpawn = false, Enabled = false, DisplayOrder = -2 })
	local panel = UiBuild.make("Frame", {
		Name = "TestFrame",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -8, 1, -8),
		Size = UDim2.fromOffset(150, 30 + #GRANTS * 30),
		BackgroundColor3 = UiBuild.PANEL,
		BackgroundTransparency = 0.2,
	}, gui) :: Frame
	UiBuild.make("UICorner", { CornerRadius = UDim.new(0, 8) }, panel)
	-- Telefonda sağ alt köşe zıplama tuşunun; panel alt ortaya küçülerek geçer.
	local scale = UiBuild.make("UIScale", {}, panel) :: UIScale
	UiBuild.onViewport(function(isPhone)
		panel.AnchorPoint = if isPhone then Vector2.new(0.5, 1) else Vector2.new(1, 1)
		panel.Position = if isPhone then UDim2.new(0.5, 0, 1, -4) else UDim2.new(1, -8, 1, -8)
		scale.Scale = if isPhone then 0.7 else 1
	end)
	local title = UiBuild.label("TitleLabel", panel, {
		Position = UDim2.fromOffset(6, 4),
		Size = UDim2.new(1, -12, 0, 22),
	})
	title.Text = Text.Get("UI.Test.Title")
	for i, kind in GRANTS do
		local grant = UiBuild.button(`{kind}Button`, panel, Text.Get(`UI.Test.{kind}`), {
			Position = UDim2.fromOffset(6, 0 + i * 30),
			Size = UDim2.new(1, -12, 0, 26),
		})
		grant.Activated:Connect(function()
			Remotes.TestGrant:FireServer(kind)
		end)
	end
	gui.Parent = localPlayer:WaitForChild("PlayerGui")
	localPlayer:GetAttributeChangedSignal("Tester"):Connect(update)
	ReplicatedStorage:GetAttributeChangedSignal("ServerRole"):Connect(update)
	update()
end

function TestController:Start() end

return TestController
