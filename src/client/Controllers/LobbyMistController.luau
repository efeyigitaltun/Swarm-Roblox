--!strict
-- Lobi sisinin ve zirve bulutlarının yavaş süzülmesi (Kasumi haritasındaki "Sis" ve "Zirve bulutları", Kişi 3).
--
-- Sis katmanları lobinin merkezi (0, 0) çevresinde döner, komşu katmanlar ters yöne. Zirve bulutları kendi
-- dağının önünde sağa sola süzülür ("Grup" niteliği aynı olan parçalar tek bulut olarak birlikte gider).
-- Sadece istemcide ve sadece lobi haritası Workspace'teyken çalışır. Parçalar SLICES dilime bölünür, her
-- karede tek dilim taşınır (telefonda takılma olmasın): 60 fps'te her parça saniyede 15 kez güncellenir.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

local MAP_WAIT = 30 -- sn
local SLICES = 4 -- ilki sis, kalanı bulutlar
local MIST_SPEED = { Sis_1 = 0.010, Sis_2 = -0.008, Sis_3 = 0.006, Sis_4 = -0.004 } -- rad/sn
local CLOUD_DRIFT = 0.075 -- rad; bulutun ortasından iki yana süzülme
local CLOUD_PERIOD = 100 -- sn; bir gidiş geliş (buluta göre biraz değişir)

local LobbyMistController = {
	Name = "LobbyMistController",
}

type Group = { Parts: { BasePart }, Base: { CFrame }, Angle: (number) -> number }
type Slice = { [string]: Group }

local function mistAngle(layer: string): (number) -> number
	local speed = MIST_SPEED[layer] or 0.005
	return function(t)
		return speed * t
	end
end

local function cloudAngle(id: number): (number) -> number
	local rate = 2 * math.pi / (CLOUD_PERIOD + (id * 17) % 40)
	local phase = id * 2.4
	return function(t)
		return CLOUD_DRIFT * math.sin(rate * t + phase)
	end
end

local function add(slices: { Slice }, part: Instance)
	if not part:IsA("BasePart") then
		return
	end
	local id = part:GetAttribute("Grup")
	local isCloud = type(id) == "number"
	local number = if type(id) == "number" then id else 0
	local slice = slices[if isCloud then 2 + number % (SLICES - 1) else 1]
	local key = if isCloud then `Bulut_{number}` else part.Name
	local group = slice[key]
	if group == nil then
		group = { Parts = {}, Base = {}, Angle = if isCloud then cloudAngle(number) else mistAngle(key) }
		slice[key] = group
	end
	table.insert(group.Parts, part)
	table.insert(group.Base, part.CFrame)
end

local function move(slice: Slice, t: number)
	local parts: { BasePart }, moved: { CFrame } = {}, {}
	for _, group in slice do
		local turn = CFrame.Angles(0, group.Angle(t), 0)
		for i, base in group.Base do
			table.insert(parts, group.Parts[i])
			table.insert(moved, turn * base)
		end
	end
	workspace:BulkMoveTo(parts, moved, Enum.BulkMoveMode.FireCFrameChanged)
end

local function run()
	local mapName = Config.Lobby.MapModelName
	if mapName == nil or ReplicatedStorage:GetAttribute("ServerRole") == "Run" then
		return
	end
	local map = workspace:WaitForChild(mapName, MAP_WAIT)
	if map == nil then
		return
	end
	local slices: { Slice } = {}
	for i = 1, SLICES do
		slices[i] = {}
	end
	for _, name in { "Sis", "Zirve bulutları" } do
		task.spawn(function()
			local folder = map:WaitForChild(name, MAP_WAIT)
			if folder == nil then
				return
			end
			-- Parçalar sonradan da gelebilir (StreamingEnabled).
			folder.ChildAdded:Connect(function(part)
				add(slices, part)
			end)
			for _, part in folder:GetChildren() do
				add(slices, part)
			end
		end)
	end

	local player = Players.LocalPlayer :: Player
	local clock, turn = 0, 0
	RunService.Heartbeat:Connect(function(delta)
		-- Run sırasında harita, antrenmanda sis klasörleri (LobbySceneController) Workspace'te değildir.
		if map.Parent ~= workspace or player:GetAttribute("InTraining") == true then
			return
		end
		clock += delta
		turn = turn % SLICES + 1
		move(slices[turn], clock)
	end)
end

function LobbyMistController:Init() end

function LobbyMistController:Start()
	task.spawn(run)
end

return LobbyMistController
