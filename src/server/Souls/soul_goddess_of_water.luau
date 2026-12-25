--!strict
-- Goddess of Water: aralıklarla kendini ve yakındaki takım arkadaşlarını iyileştirir.
local ServerScriptService = game:GetService("ServerScriptService")

local Behaviors = require(ServerScriptService.Server.Core.Behaviors)
local SoulSound = require(ServerScriptService.Server.Core.SoulSound)

return Behaviors.soul({
	Id = "soul_goddess_of_water",
	Passive = function(owner, passive, _tier, ctx, _dt)
		local state = ctx.GetSoulState(owner)
		local origin = ctx.GetPlayerPosition(owner)
		local now = ctx.Now()
		if state.NextAt == nil then
			state.NextAt = now + passive.Interval -- run başında can dolu: ilk iyileştirme boşa gitmesin
		end
		if origin == nil or now < state.NextAt then
			return
		end
		state.NextAt = now + passive.Interval
		ctx.SpawnEffect({ EffectId = "HolyWater", Position = origin, Radius = passive.Range })
		SoulSound.Play(owner, "soul_goddess_of_water", "Passive", ctx)
		for _, player in ctx.GetPlayers() do
			local position = ctx.GetPlayerPosition(player)
			if position then
				local dx, dz = position.X - origin.X, position.Z - origin.Z
				if dx * dx + dz * dz <= passive.Range * passive.Range then
					ctx.HealPlayer(player, passive.Heal)
				end
			end
		end
	end,
})
