--!strict
-- Sadece Studio: istemcinin gördüğü mob durumunu test araçlarına açar.
-- Studio araçları ayrı bir Lua ortamında çalıştığı için controller'a bu BindableFunction ile ulaşılır:
--   Players.LocalPlayer.PlayerScripts.MobSyncDebugCommand:Invoke("state")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

if not RunService:IsStudio() then
	return
end

local MobRenderer = require(script.Parent.Parent.Controllers.MobRenderer)
local MobSyncController = require(script.Parent.Parent.Controllers.MobSyncController)
local ProjectileRenderer = require(script.Parent.Parent.Controllers.ProjectileRenderer)

local command = Instance.new("BindableFunction")
command.Name = "MobSyncDebugCommand"
command.OnInvoke = function(action: string): any
	if action == "state" then
		local positions: { [string]: { number } } = {}
		for slot, mob in MobSyncController:GetMobs() do
			if mob.Alive then
				positions[tostring(slot)] = { mob.Uid, mob.Position.X, mob.Position.Y, mob.Position.Z }
			end
		end
		return { Alive = MobSyncController:GetAliveCount(), Positions = positions }
	elseif action == "stats" then
		return MobSyncController:TakeStats()
	elseif action == "render" then
		return MobRenderer:GetStats()
	elseif action == "projectiles" then
		return ProjectileRenderer:TakeStats()
	end
	return nil
end
command.Parent = (Players.LocalPlayer :: Player):WaitForChild("PlayerScripts")
