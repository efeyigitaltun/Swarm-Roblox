--!strict
-- Lobide run haritası seçimi (Config/Maps): menüdeki düğme sıradaki haritaya geçer. Seçim sunucuda
-- oyuncunun "SelectedMap" niteliğinde durur; portalda sıranın ilki (parti lideri) haritayı belirler.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Maps = require(ReplicatedStorage.Shared.Progression.Maps)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)

local SPEC: UiBuild.Spec = {
	MapButton = "GuiButton",
}

local localPlayer = Players.LocalPlayer
local MapController = {}

local gui: ScreenGui
local mapButton: GuiButton

local function placeholder(screen: ScreenGui)
	local created = UiBuild.button("MapButton", screen, "", {
		BackgroundColor3 = Color3.fromRGB(70, 90, 160),
	})
	UiBuild.menuSlot(created, 9)
end

local function render()
	local map = Maps.Resolve(localPlayer:GetAttribute("SelectedMap"))
	if mapButton:IsA("TextButton") then
		mapButton.Text = Text.Format("UI.Map.Button", Text.Get(map.NameKey))
	end
	mapButton:SetAttribute("Map", map.Id)
end

local function updateRole()
	gui.Enabled = ReplicatedStorage:GetAttribute("ServerRole") ~= "Run"
end

-- Test için: ekranın görünen hali.
function MapController.GetState(_self: typeof(MapController)): { [string]: any }
	return {
		Enabled = gui.Enabled,
		Selected = mapButton:GetAttribute("Map"),
		Text = if mapButton:IsA("TextButton") then mapButton.Text else "",
	}
end

function MapController:Init()
	gui = UiBuild.screen("MapGui", SPEC, placeholder)
	mapButton = UiBuild.get(gui, "MapButton")
	mapButton.Activated:Connect(function()
		Remotes.MapSelect:FireServer(Maps.NextOf(Maps.Resolve(localPlayer:GetAttribute("SelectedMap")).Id).Id)
	end)
	localPlayer:GetAttributeChangedSignal("SelectedMap"):Connect(render)
	ReplicatedStorage:GetAttributeChangedSignal("ServerRole"):Connect(updateRole)
	Text.OnChanged(render)
	render()
	updateRole()
end

function MapController:Start() end

return MapController
