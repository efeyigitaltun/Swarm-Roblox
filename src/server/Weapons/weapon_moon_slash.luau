--!strict
-- F1-2 evrimi Ay Kesiği: oyuncu kendi etrafında döner, yarıçap içindeki her yöndeki moblara hasar.
-- Yay Kılıcı'nın 360° hali; yön gerekmez. Yakında mob yoksa ateşlemez (bekleme başlamaz).
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)

local hits = {} -- tekrar kullanılan sonuç tablosu

return WeaponBase.define({
	Id = "weapon_moon_slash",
	Fire = function(weapon, ctx, level, stats)
		local origin = ctx.GetPlayerPosition(weapon.Owner)
		if origin == nil then
			return false
		end
		local radius = level.Range * (1 + (stats.Area or 0))
		local count = ctx.FindMobsInRadius(origin, radius, hits)
		if count == 0 then
			return false
		end
		for i = 1, count do
			ctx.DealDamage(hits[i], level.Damage, weapon.Source)
		end
		ctx.SpawnEffect({ EffectId = "MoonSlash", Position = origin, Radius = radius })
		return true
	end,
})
