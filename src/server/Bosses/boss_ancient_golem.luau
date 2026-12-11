--!strict
-- YER TUTUCU ana boss davranışı: Taş Golem'in saldırılarını kullanır (denge sayıları Config'te).
local ServerScriptService = game:GetService("ServerScriptService")

local Behaviors = require(ServerScriptService.Server.Core.Behaviors)
local StoneGolem = require(script.Parent.boss_stone_golem) :: Behaviors.BossDefinition

return Behaviors.boss({
	Id = "boss_ancient_golem",
	Attacks = StoneGolem.Attacks,
})
