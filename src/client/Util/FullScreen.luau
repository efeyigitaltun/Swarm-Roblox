--!strict
-- Tam ekran lobi ekranları (Soul çağırma, Envanter): açıkken diğer ekranları, oyuncu listesini ve sohbeti gizler,
-- kapanınca geri getirir. Yerel oyuncunun "FullScreenOpen" niteliği açık olduğunu bildirir (rehber kutusu gizlenir).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local localPlayer = Players.LocalPlayer :: Player

-- Tam ekranda da açık kalanlar (TutorialGui'yi kendi controller'ı gizler).
local KEEP_GUIS = { SoulInfoGui = true, NoticeGui = true, TouchGui = true, TutorialGui = true, PreloadGui = true }
-- Rol run'a dönerse bunları kendi controller'ları kapatır: geri açılmaz.
local LOBBY_GUIS = {
	GachaGui = true,
	GachaMenuGui = true,
	PartyGui = true,
	SoulGui = true,
	EquipmentGui = true,
	EquipmentMenuGui = true,
	AchievementsGui = true,
	ShopGui = true,
	DailyGui = true,
	TreeGui = true,
	WeaponGui = true,
	RoomGui = true,
}
local HIDDEN_CORE = { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Chat }

local FullScreen = {}

local current: ScreenGui? = nil
local hiddenGuis: { ScreenGui } = {}
local hiddenCore: { Enum.CoreGuiType } = {}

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
		FullScreen.Leave(current)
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

return FullScreen
