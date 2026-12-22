--!strict
-- Soul atılmaları ve sıçramaları (sunucu: Core/PlayerDash). Bitiş noktasını sunucu verir; karakteri istemci yönettiği
-- için hareket burada, akıcı oynatılır.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)

local DashController = {
	Name = "DashController",
}

local current: RBXScriptConnection? = nil

local function stop()
	if current then
		current:Disconnect()
		current = nil
	end
end

function DashController:Init()
	Remotes.PlayerDash.OnClientEvent:Connect(function(target: Vector3, duration: number, height: number)
		stop()
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not (root and root:IsA("BasePart")) then
			return
		end
		local start = root.Position
		local elapsed = 0
		current = RunService.PreSimulation:Connect(function(dt)
			elapsed += dt
			local alpha = math.min(elapsed / math.max(duration, 1 / 60), 1)
			-- Oyun durduysa (kart ekranı) kök sabitlenir: atılma yarıda kalır.
			if root.Parent == nil or root.Anchored then
				stop()
				return
			end
			local lift = Vector3.new(0, 4 * height * alpha * (1 - alpha), 0)
			root.CFrame = CFrame.new(start:Lerp(target, alpha) + lift) * root.CFrame.Rotation
			root.AssemblyLinearVelocity = Vector3.zero
			if alpha >= 1 then
				stop()
			end
		end)
	end)
end

function DashController:Start() end

return DashController
