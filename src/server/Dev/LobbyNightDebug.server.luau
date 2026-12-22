--!strict
-- Sadece Studio: lobide N tuşu (client/Dev/LobbyNightKey) gece <-> gündüz değiştirir.
-- Workspace "SwarmLobbyNight" niteliğini yazar, SkyService uygular. Gerçek oyunda çalışmaz.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

if not RunService:IsStudio() then
	return
end

local remote = Instance.new("RemoteEvent")
remote.Name = "DevLobbyNight"
remote.OnServerEvent:Connect(function()
	workspace:SetAttribute("SwarmLobbyNight", workspace:GetAttribute("SwarmLobbyNight") ~= true)
end)
remote.Parent = ReplicatedStorage
