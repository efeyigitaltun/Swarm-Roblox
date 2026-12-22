--!strict
-- ÖRNEK Soul yeteneği: oyuncunun etrafındaki tüm moblara hasar veren tüy fırtınası.
-- Tier başına hasar artışı Config'teki Skill.DamagePerTier'dan gelir.
local ServerScriptService = game:GetService("ServerScriptService")

local Behaviors = require(ServerScriptService.Server.Core.Behaviors)

local hits = {} -- tekrar kullanılan sonuç tablosu (döngüde tablo yaratmamak için)

return Behaviors.soul({
	Id = "soul_crow_ninja",
	Skill = function(owner, ability, tier, ctx, source)
		local origin = ctx.GetPlayerPosition(owner)
		if origin == nil then
			return false
		end
		local damage = (ability.Damage or 0) * (1 + (tier - 1) * (ability.DamagePerTier or 0))
		local count = ctx.FindMobsInRadius(origin, ability.Range or 0, hits)
		for i = 1, count do
			ctx.DealDamage(hits[i], damage, source)
		end
		return true
	end,
})
