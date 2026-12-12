--!strict
-- Lobi odası penceresi. Boş odaya giren lider ya da tek oyuncu odanın sahibi olur; sunucu ona
-- RoomState gönderir ve bu pencere açılır. Sahip haritayı ve zorluğu seçer, "Başlat"a basar.
-- Odadan çıkınca (ya da sahiplik geçince) sunucu nil gönderir, pencere kapanır.
--
--   RoomGui > RoomFrame > RoomTitleLabel, RoomMapButton, RoomDifficultyButton, RoomPlayersLabel,
--                         RoomHintLabel, RoomStartButton
--
-- Seçenekler sadece gösterilir; sunucu her seçimi doğrular (zorluk odadakilerin hepsinde açık olmalı).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Difficulty = require(ReplicatedStorage.Shared.Progression.Difficulty)
local Maps = require(ReplicatedStorage.Shared.Progression.Maps)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)

local make, label, button = UiBuild.make, UiBuild.label, UiBuild.button

local SPEC: UiBuild.Spec = {
	RoomFrame = "GuiObject",
	["RoomFrame/RoomTitleLabel"] = "TextLabel",
	["RoomFrame/RoomMapButton"] = "TextButton",
	["RoomFrame/RoomDifficultyButton"] = "TextButton",
	["RoomFrame/RoomPlayersLabel"] = "TextLabel",
	["RoomFrame/RoomHintLabel"] = "TextLabel",
	["RoomFrame/RoomStartButton"] = "TextButton",
}

type RoomState = {
	Room: string,
	Map: string,
	Difficulty: string,
	Allowed: { string },
	Started: boolean,
	Count: number,
	Max: number,
}

local RoomController = {}

local gui: ScreenGui
local frame: GuiObject
local mapButton: TextButton
local difficultyButton: TextButton
local playersLabel: TextLabel
local hintLabel: TextLabel
local startButton: TextButton
local state: RoomState? = nil

local function placeholder(screen: ScreenGui)
	local panel = make("Frame", {
		Name = "RoomFrame",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -110),
		Size = UDim2.fromOffset(340, 250),
		BackgroundColor3 = UiBuild.PANEL,
		BackgroundTransparency = 0.1,
		BorderSizePixel = 0,
		Visible = false,
	}, screen) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 10) }, panel)
	UiBuild.fitHeight(panel)
	label("RoomTitleLabel", panel, {
		Position = UDim2.fromOffset(10, 8),
		Size = UDim2.new(1, -20, 0, 30),
	})
	button("RoomMapButton", panel, "", {
		Position = UDim2.fromOffset(10, 46),
		Size = UDim2.new(1, -20, 0, 36),
	})
	button("RoomDifficultyButton", panel, "", {
		Position = UDim2.fromOffset(10, 88),
		Size = UDim2.new(1, -20, 0, 36),
	})
	label("RoomPlayersLabel", panel, {
		Position = UDim2.fromOffset(10, 130),
		Size = UDim2.new(1, -20, 0, 20),
		Font = Enum.Font.Gotham,
	})
	label("RoomHintLabel", panel, {
		Position = UDim2.fromOffset(10, 152),
		Size = UDim2.new(1, -20, 0, 36),
		Font = Enum.Font.Gotham,
		TextWrapped = true,
	})
	button("RoomStartButton", panel, "", {
		Position = UDim2.fromOffset(10, 196),
		Size = UDim2.new(1, -20, 0, 44),
		BackgroundColor3 = UiBuild.ACCENT,
	})
end

local function render()
	local current = state
	frame.Visible = current ~= nil and ReplicatedStorage:GetAttribute("ServerRole") ~= "Run"
	if current == nil then
		return
	end
	local mode = Difficulty.Get(current.Difficulty)
	mapButton.Text = Text.Format("UI.Room.Map", Text.Get(Maps.Resolve(current.Map).NameKey))
	difficultyButton.Text = Text.Format("UI.Room.Difficulty", if mode then Text.Get(mode.NameKey) else "")
	playersLabel.Text = Text.Format("UI.Room.Players", current.Count, current.Max)
	hintLabel.Text = Text.Get(if current.Started then "UI.Room.Counting" else "UI.Room.Hint")
	startButton.Text = Text.Get(if current.Started then "UI.Room.Cancel" else "UI.Room.Start")
	-- Seçim geri sayım sırasında da değişebilir; tek seçenek varsa düğme yine görünür.
	difficultyButton.AutoButtonColor = #current.Allowed > 1
	mapButton.AutoButtonColor = #Config.Maps.Maps > 1
end

-- Sıradaki zorluk: odadakilerin hepsinin açtıkları arasında döner.
local function nextDifficulty(current: RoomState): string
	local allowed = current.Allowed
	if #allowed == 0 then
		return current.Difficulty
	end
	local index = table.find(allowed, current.Difficulty) or 0
	return allowed[index % #allowed + 1]
end

-- Test için: pencerenin görünen hali.
function RoomController.GetState(_self: typeof(RoomController)): { [string]: any }
	return {
		Visible = frame.Visible,
		Room = if state then state.Room else nil,
		Map = mapButton.Text,
		Difficulty = difficultyButton.Text,
		Players = playersLabel.Text,
		Start = startButton.Text,
	}
end

function RoomController:Init()
	gui = UiBuild.screen("RoomGui", SPEC, placeholder)
	frame = UiBuild.get(gui, "RoomFrame")
	mapButton = UiBuild.get(gui, "RoomFrame/RoomMapButton")
	difficultyButton = UiBuild.get(gui, "RoomFrame/RoomDifficultyButton")
	playersLabel = UiBuild.get(gui, "RoomFrame/RoomPlayersLabel")
	hintLabel = UiBuild.get(gui, "RoomFrame/RoomHintLabel")
	startButton = UiBuild.get(gui, "RoomFrame/RoomStartButton")
	UiBuild.setTexts(gui, { ["RoomFrame/RoomTitleLabel"] = "UI.Room.Title" })

	mapButton.Activated:Connect(function()
		local current = state
		if current then
			Remotes.RoomSelect:FireServer(current.Room, Maps.NextOf(current.Map).Id, current.Difficulty)
		end
	end)
	difficultyButton.Activated:Connect(function()
		local current = state
		if current then
			Remotes.RoomSelect:FireServer(current.Room, current.Map, nextDifficulty(current))
		end
	end)
	startButton.Activated:Connect(function()
		local current = state
		if current then
			Remotes.RoomStart:FireServer(current.Room, not current.Started)
		end
	end)
	Remotes.RoomState.OnClientEvent:Connect(function(received: RoomState?)
		state = received
		render()
	end)
	ReplicatedStorage:GetAttributeChangedSignal("ServerRole"):Connect(function()
		if ReplicatedStorage:GetAttribute("ServerRole") == "Run" then
			state = nil
		end
		render()
	end)
	Text.OnChanged(render)
	render()
end

function RoomController:Start() end

return RoomController
