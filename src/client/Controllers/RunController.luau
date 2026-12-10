--!strict
-- Run'a özel ekranlar (yer tutucu UI; Kişi 3'ün tasarımı aynı adlarla bağlanabilir).
--
--   RunGui > BossFrame > BossNameLabel, BossBarFrame > BossFillFrame
--            ReplicatedStorage "BossId" / "BossHealth" (0..1) niteliklerinden; boss yoksa gizli.
--   RunGui > ResultFrame > ResultTitleLabel, ResultStatsLabel, ReturnLabel
--            Remotes.RunEnded ile gelen özet (Types.RunSummary); lobiye dönüşe geri sayar.
--
-- Değerler sadece gösterilir; hepsi sunucuda hesaplanır.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)

local make, label = UiBuild.make, UiBuild.label

local RunController = {}

local localPlayer = Players.LocalPlayer :: Player
local gui: ScreenGui
local bossFrame: Frame
local bossName: TextLabel
local bossFill: Frame
local resultFrame: Frame
local resultTitle: TextLabel
local resultStats: TextLabel
local returnLabel: TextLabel
local resultToken = 0
local lastSummary: { [string]: any }? = nil

local function formatTime(seconds: number): string
	local total = math.floor(seconds)
	return string.format("%d:%02d", total // 60, total % 60)
end

local function updateBoss()
	local bossId = ReplicatedStorage:GetAttribute("BossId")
	local config = type(bossId) == "string" and Config.Bosses[bossId]
	if not config then
		bossFrame.Visible = false
		return
	end
	local health = ReplicatedStorage:GetAttribute("BossHealth")
	local ratio = if type(health) == "number" then math.clamp(health, 0, 1) else 1
	bossName.Text = Text.Get(config.DisplayNameKey)
	bossFill.Size = UDim2.fromScale(ratio, 1)
	bossFrame.Visible = true
end

local function updateRole()
	gui.Enabled = ReplicatedStorage:GetAttribute("ServerRole") == "Run"
	if not gui.Enabled then
		resultFrame.Visible = false
	end
end

local function showResult(summary: any)
	if type(summary) ~= "table" then
		return
	end
	lastSummary = summary
	local victory = summary.Result == "Victory"
	resultTitle.Text = Text.Get(if victory then "UI.Run.Victory" else "UI.Run.Defeat")
	resultTitle.TextColor3 = if victory then Color3.fromRGB(255, 215, 90) else Color3.fromRGB(230, 90, 90)
	resultStats.Text = table.concat({
		Text.Format("UI.Run.Time", formatTime(tonumber(summary.Time) or 0)),
		Text.Format("UI.Run.Kills", tonumber(summary.Kills) or 0),
		Text.Format("UI.Run.Level", tonumber(summary.Level) or 1),
		Text.Format("UI.Run.Gold", tonumber(summary.Gold) or 0),
	}, "\n")
	resultFrame.Visible = true
	bossFrame.Visible = false

	resultToken += 1
	local token = resultToken
	local remaining = math.max(math.floor(tonumber(summary.ReturnIn) or 0), 0)
	task.spawn(function()
		while token == resultToken and remaining >= 0 do
			returnLabel.Text = Text.Format("UI.Run.Returning", remaining)
			task.wait(1)
			remaining -= 1
		end
	end)
end

local function build()
	gui = make("ScreenGui", {
		Name = "RunGui",
		ResetOnSpawn = false,
		Enabled = false,
		DisplayOrder = 5,
	}, localPlayer:WaitForChild("PlayerGui"))

	bossFrame = make("Frame", {
		Name = "BossFrame",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 70),
		Size = UDim2.new(0.5, 0, 0, 46),
		BackgroundTransparency = 1,
		Visible = false,
	}, gui)
	bossName = label("BossNameLabel", bossFrame, { Size = UDim2.new(1, 0, 0, 20) })
	local bar = make("Frame", {
		Name = "BossBarFrame",
		Position = UDim2.fromOffset(0, 24),
		Size = UDim2.new(1, 0, 0, 18),
		BackgroundColor3 = UiBuild.PANEL,
		BorderSizePixel = 0,
	}, bossFrame)
	make("UICorner", { CornerRadius = UDim.new(0, 6) }, bar)
	bossFill = make("Frame", {
		Name = "BossFillFrame",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(200, 60, 60),
		BorderSizePixel = 0,
	}, bar)
	make("UICorner", { CornerRadius = UDim.new(0, 6) }, bossFill)

	resultFrame = make("Frame", {
		Name = "ResultFrame",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(340, 260),
		BackgroundColor3 = UiBuild.PANEL,
		BackgroundTransparency = 0.1,
		BorderSizePixel = 0,
		Visible = false,
	}, gui)
	make("UICorner", { CornerRadius = UDim.new(0, 10) }, resultFrame)
	resultTitle = label("ResultTitleLabel", resultFrame, {
		Position = UDim2.fromOffset(10, 12),
		Size = UDim2.new(1, -20, 0, 44),
	})
	resultStats = label("ResultStatsLabel", resultFrame, {
		Position = UDim2.fromOffset(20, 66),
		Size = UDim2.new(1, -40, 0, 130),
		Font = Enum.Font.Gotham,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	returnLabel = label("ReturnLabel", resultFrame, {
		Position = UDim2.new(0, 10, 1, -44),
		Size = UDim2.new(1, -20, 0, 30),
		Font = Enum.Font.Gotham,
		TextColor3 = Color3.fromRGB(190, 190, 205),
	})
end

-- Test için: ekranların görünen hali.
function RunController.GetState(_self: typeof(RunController)): { [string]: any }
	return {
		Enabled = gui.Enabled,
		BossVisible = bossFrame.Visible,
		BossName = bossName.Text,
		BossFill = bossFill.Size.X.Scale,
		ResultVisible = resultFrame.Visible,
		ResultTitle = resultTitle.Text,
		ResultStats = resultStats.Text,
		Return = returnLabel.Text,
		Summary = lastSummary,
	}
end

function RunController:Init()
	build()
	for _, attribute in { "BossId", "BossHealth" } do
		ReplicatedStorage:GetAttributeChangedSignal(attribute):Connect(updateBoss)
	end
	ReplicatedStorage:GetAttributeChangedSignal("ServerRole"):Connect(updateRole)
	Remotes.RunEnded.OnClientEvent:Connect(showResult)
	updateRole()
	updateBoss()
end

function RunController:Start() end

return RunController
