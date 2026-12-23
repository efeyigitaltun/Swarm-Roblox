--!strict
-- Fang Over Fang: yaralı düşmana fazla hasar.
local ServerScriptService = game:GetService("ServerScriptService")

local Behaviors = require(ServerScriptService.Server.Core.Behaviors)

return Behaviors.soul({
	Id = "soul_fang_over_fang",
	DamageDealt = function(_owner, passive, _ctx, mob, _source)
		return if mob.Health < mob.MaxHealth * passive.Threshold then 1 + passive.DamageBonus else 1
	end,
})
