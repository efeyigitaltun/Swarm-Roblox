--!strict
-- Lobi pencereleri (Mağaza, Envanter, Ağaç ...): açıkken diğer ekranları, oyuncu listesini ve sohbeti gizler,
-- kapanınca geri getirir. Bind: pencere açılıp kapandıkça kendiliğinden. Yerel oyuncunun "FullScreenOpen" niteliği açık olduğunu bildirir (rehber kutusu gizlenir).
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local localPlayer = Players.LocalPlayer :: Player

-- Tam ekranda da açık kalanlar (TutorialGui'yi kendi controller'ı gizler).
local KEEP_GUIS = {
	SoulInfoGui = true,
	NoticeGui = true,
	PartyInviteGui = true,
	TouchGui = true,
	TutorialGui = true,
	PreloadGui = true,
}
-- Rol run'a dönerse bunları kendi controller'ları kapatır: geri açılmaz.
local LOBBY_GUIS = {
	GachaGui = true,
	GachaMenuGui = true,
	PartyGui = true,
	SoulGui = true,
	EquipmentGui = true,
	ChestGui = true,
	EquipmentMenuGui = true,
	AchievementsGui = true,
	ShopGui = true,
	DailyGui = true,
	TreeGui = true,
	RoomGui = true,
}
local HIDDEN_CORE = { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Chat }

local FullScreen = {}

local current: ScreenGui? = nil
local frames: { [ScreenGui]: { GuiObject } } = {} -- Bind ile bağlanan pencereler
local hiddenGuis: { ScreenGui } = {}
local hiddenCore: { Enum.CoreGuiType } = {}

-- Telefonda joystick ve zıplama düğmesi menülerin köşesine biniyordu: pencere, kart seçimi ya da sonuç açıkken gizlenir.
local function updateTouch()
	GuiService.TouchControlsEnabled = localPlayer:GetAttribute("FullScreenOpen") ~= true
		and localPlayer:GetAttribute("CardPickOpen") ~= true
		and localPlayer:GetAttribute("RunOverlay") ~= "Result"
end
for _, name in { "FullScreenOpen", "CardPickOpen", "RunOverlay" } do
	localPlayer:GetAttributeChangedSignal(name):Connect(updateTouch)
end

function FullScreen.Leave(gui: ScreenGui)
	if current ~= gui then
		return
	end
	current = nil
	local run = ReplicatedStorage:GetAttribute("ServerRole") == "Run"
	for _, screen in hiddenGuis do
		if not (run and LOBBY_GUIS[screen.Name]) then
			screen.Enabled = true
		end
	end
	table.clear(hiddenGuis)
	for _, kind in hiddenCore do
		StarterGui:SetCoreGuiEnabled(kind, true)
	end
	table.clear(hiddenCore)
	localPlayer:SetAttribute("FullScreenOpen", false)
end

function FullScreen.Enter(gui: ScreenGui)
	if current == gui then
		return
	elseif current then
		local open = current :: ScreenGui
		for _, openFrame in frames[open] or {} do
			openFrame.Visible = false -- önceki pencere kapanır
		end
		FullScreen.Leave(open)
	end
	local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
	if playerGui == nil then
		return
	end
	current = gui
	for _, screen in playerGui:GetChildren() do
		if screen:IsA("ScreenGui") and screen ~= gui and screen.Enabled and not KEEP_GUIS[screen.Name] then
			screen.Enabled = false
			table.insert(hiddenGuis, screen)
		end
	end
	for _, kind in HIDDEN_CORE do
		if StarterGui:GetCoreGuiEnabled(kind) then
			StarterGui:SetCoreGuiEnabled(kind, false)
			table.insert(hiddenCore, kind)
		end
	end
	localPlayer:SetAttribute("FullScreenOpen", true)
end

-- Pencere (gui'nin içindeki frame) görünürken tam ekran davranışı; aynı gui'deki diğer parçalar (menü düğmesi)
-- da o sırada gizlenir. when false dönerse sadece bu gizlenir, diğer ekranlara dokunulmaz (run'da Ayarlar).
function FullScreen.Bind(gui: ScreenGui, frame: GuiObject, when: (() -> boolean)?)
	local windows = frames[gui] or {}
	frames[gui] = windows
	table.insert(windows, frame)
	local hidden: { GuiObject } = {}
	frame:GetPropertyChangedSignal("Visible"):Connect(function()
		if frame.Visible then
			for _, child in gui:GetChildren() do
				if child ~= frame and child:IsA("GuiObject") and child.Visible then
					child.Visible = false
					-- Aynı ekrandaki başka pencere kapanır, geri açılmaz.
					if table.find(windows, child) == nil then
						table.insert(hidden, child)
					end
				end
			end
			if when == nil or when() then
				FullScreen.Enter(gui)
			end
		else
			for _, child in hidden do
				child.Visible = true
			end
			table.clear(hidden)
			FullScreen.Leave(gui)
		end
	end)
end

return FullScreen
