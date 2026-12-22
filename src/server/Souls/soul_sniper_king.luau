--!strict
-- Sniper King: uzaktaki düşmana fazla hasar.
local ServerScriptService = game:GetService("ServerScriptService")

local Behaviors = require(ServerScriptService.Server.Core.Behaviors)

return Behaviors.soul({
	Id = "soul_sniper_king",
	DamageDealt = function(owner, passive, ctx, mob, _source)
		local origin = ctx.GetPlayerPosition(owner)
		if origin == nil then
			return 1
		end
		local dx, dz = mob.Position.X - origin.X, mob.Position.Z - origin.Z
		return if dx * dx + dz * dz > passive.Range * passive.Range then 1 + passive.DamageBonus else 1
	end,
})
