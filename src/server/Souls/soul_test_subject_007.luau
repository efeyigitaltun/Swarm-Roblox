--!strict
-- Test Subject 007: bosslardan daha az hasar alır.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Behaviors = require(ServerScriptService.Server.Core.Behaviors)

return Behaviors.soul({
	Id = "soul_test_subject_007",
	DamageTaken = function(_owner, passive, _ctx, source)
		return if Config.Bosses[source.SourceId] then 1 - passive.BossDamageReduction else 1
	end,
})
