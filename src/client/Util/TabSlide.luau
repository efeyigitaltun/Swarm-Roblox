--!strict
-- Envanter penceresinin sekmeleri (Ekipman, Soul'lar) iki ayrı ekrandır. Geçişte açık sekmenin parçaları kenarlara
-- kayar, yeni sekmeninkiler kenarlardan gelir; karakter (Util/SoulStage) silinmeden yeni yerine süzülür. Başlık ve
-- arka plan iki ekranda aynı yerde olduğu için sabit görünür. Süreler: Config/SoulScreen.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SETTINGS = require(ReplicatedStorage.Shared.Config.SoulScreen)
local DesignKit = require(script.Parent.DesignKit)
local SoulStage = require(script.Parent.SoulStage)

-- Katmanın ekrandan çıkana kadar gittiği yol (tasarım pikseli); geniş ekranın kenar payı dahil.
local AWAY: { [string]: Vector2 } = {
	LeftLayer = Vector2.new(-1000, 0),
	MiddleLayer = Vector2.new(0, 1000),
	RightLayer = Vector2.new(1000, 0),
}

export type Layers = { Left: Frame, Middle: Frame, Right: Frame }
type Slide = { From: GuiObject, To: GuiObject, Start: number, Switched: boolean }

local TabSlide = {}

local slide: Slide? = nil
local connection: RBXScriptConnection? = nil

-- Ekranın parçaları bu katmanlara konur; karakter katmanların altında, doğrudan panelde durur.
function TabSlide.layers(panel: Instance): Layers
	local function layer(name: string): Frame
		local object = DesignKit.frame(panel, name, 0, 0, 1920, 1080)
		object.ZIndex = 2
		return object
	end
	return { Left = layer("LeftLayer"), Middle = layer("MiddleLayer"), Right = layer("RightLayer") }
end

-- share: 0 yerinde, 1 ekranın dışında.
local function place(root: GuiObject, share: number)
	local panel = root:FindFirstChild("ScreenFrame")
	if panel == nil then
		return
	end
	for name, away in AWAY do
		local layer = panel:FindFirstChild(name)
		if layer and layer:IsA("GuiObject") then
			layer.Position = UDim2.fromOffset(away.X * share, away.Y * share)
		end
	end
end

local function finish(current: Slide)
	slide = nil
	if connection then
		connection:Disconnect()
		connection = nil
	end
	place(current.From, 0)
	place(current.To, 0)
end

local function step()
	local current = slide
	if current == nil then
		return
	end
	local passed = os.clock() - current.Start
	if current.Switched then
		local k = math.min(passed / SETTINGS.TabInTime, 1)
		if k >= 1 or not current.To.Visible then
			finish(current)
		else
			place(current.To, (1 - k) ^ 3)
		end
		return
	end
	if not current.From.Visible then
		finish(current) -- kayarken pencere kapatıldı
		return
	end
	local k = math.min(passed / SETTINGS.TabOutTime, 1)
	place(current.From, k * k)
	if k < 1 then
		return
	end
	current.Switched = true
	current.Start = os.clock()
	place(current.To, 1)
	SoulStage.Travel(SETTINGS.TabInTime)
	current.From.Visible = false
	current.To.Visible = true
	place(current.From, 0)
end

-- from: açık ekranın kökü, to: açılacak ekranın kökü. Geçiş sürerken yeni istek yok sayılır.
function TabSlide.go(from: GuiObject, to: GuiObject)
	if slide or not from.Visible then
		return
	end
	slide = { From = from, To = to, Start = os.clock(), Switched = false }
	connection = RunService.RenderStepped:Connect(step)
end

return TabSlide
