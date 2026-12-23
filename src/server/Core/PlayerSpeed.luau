--!strict
-- Oyuncunun yürüme hızı (stud/sn): taban * (1 + MoveSpeed statı). Taban hız lobide
-- Config/Lobby WalkSpeed, run'da Config/StatRules BaseWalkSpeed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local ServerRole = require(ServerScriptService.Server.Core.ServerRole)
local Types = require(ReplicatedStorage.Shared.Types)

local PlayerSpeed = {}

function PlayerSpeed.Get(stats: Types.Stats): number
	local base = if ServerRole.Get() == "Lobby" then Config.Lobby.WalkSpeed else Config.StatRules.BaseWalkSpeed
	return base * (1 + (stats.MoveSpeed or 0))
end

return PlayerSpeed
