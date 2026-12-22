--!strict
-- Pan Hime. Pasif: yakındaki takım arkadaşlarına ve kendine can yeniler. Q: bütün takıma geçici kalkan.
-- Ulti: en önce düşen takım arkadaşını yanında diriltir; tek başınaysa canını tamamen doldurur.
local ServerScriptService = game:GetService("ServerScriptService")

local Behaviors = require(ServerScriptService.Server.Core.Behaviors)

return Behaviors.soul({
	Id = "soul_pan_hime",
	Passive = function(owner, passive, _tier, ctx, dt)
		local origin = ctx.GetPlayerPosition(owner)
		if origin == nil then
			return
		end
		local range = passive.Range or 0
		local amount = (passive.HealPerSecond or 0) * dt
		for _, player in ctx.GetPlayers() do
			local position = ctx.GetPlayerPosition(player)
			if position then
				local dx, dz = position.X - origin.X, position.Z - origin.Z
				if dx * dx + dz * dz <= range * range then
					ctx.HealPlayer(player, amount)
				end
			end
		end
	end,
	Skill = function(_owner, ability, _tier, ctx, _source)
		for _, player in ctx.GetPlayers() do
			ctx.ShieldPlayer(player, ability.Shield or 0, ability.Duration or 0)
		end
		return true
	end,
	Ultimate = function(owner, ability, _tier, ctx, _source)
		local result = ctx.ReviveTeammate(owner, ability.ReviveHealth or 1, ability.ReviveProtection or 0)
		if result == "Revived" then
			return true
		elseif result == "NoneDead" then
			return false, "UI.Notice.NoFallenTeammate"
		end
		if ctx.HealPlayer(owner, math.huge) <= 0 then
			return false, "UI.Notice.HealthFull"
		end
		return true
	end,
})
