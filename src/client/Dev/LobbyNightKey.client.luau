--!strict
-- Sadece Studio: lobide N tuşu gece <-> gündüz değiştirir (server/Dev/LobbyNightDebug).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

if not RunService:IsStudio() then
	return
end

local remote = ReplicatedStorage:WaitForChild("DevLobbyNight", 30)
if remote and remote:IsA("RemoteEvent") then
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.N then
			remote:FireServer()
		end
	end)
end
