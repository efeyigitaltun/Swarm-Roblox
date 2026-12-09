--!strict
-- ÖRNEK Soul yeteneği: oyuncunun etrafındaki tüm moblara hasar veren tüy fırtınası.
-- Tier başına hasar artışı Config'teki Ability.DamagePerTier'dan gelir.
local ServerScriptService = game:GetService("ServerScriptService")

local Behaviors = require(ServerScriptService.Server.Core.Behaviors)

local hits = {} -- tekrar kullanılan sonuç tablosu (döngüde tablo yaratmamak için)

return Behaviors.soul({
	Id = "soul_crow_ninja",
	Activate = function(owner, ability, tier, ctx, source)
		local origin = ctx.GetPlayerPosition(owner)
		if origin == nil then
			return
		end
		local damage = ability.Damage * (1 + (tier - 1) * ability.DamagePerTier)
		local count = ctx.FindMobsInRadius(origin, ability.Range, hits)
		for i = 1, count do
			ctx.DealDamage(hits[i], damage, source)
		end
	end,
})
