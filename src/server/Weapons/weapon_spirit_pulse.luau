--!strict
-- ÖRNEK alan silahı: yakında mob varsa oyuncunun etrafına ruh dalgası yayar.
-- Mermi yok: hedefler doğrudan FindMobsInRadius ile bulunur; istemciye sadece efekt gider.
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)

local hits = {} -- tekrar kullanılan sonuç tablosu

return WeaponBase.define({
	Id = "weapon_spirit_pulse",
	Fire = function(weapon, ctx, level, stats)
		local origin = ctx.GetPlayerPosition(weapon.Owner)
		if origin == nil then
			return false
		end
		-- Yakında hiç mob yoksa boşa ateşleme: bekleme sıfırlanmaz.
		if ctx.FindNearestMob(origin, level.Range) == nil then
			return false
		end
		local radius = (level.Area or level.Range) * (1 + (stats.Area or 0))
		local count = ctx.FindMobsInRadius(origin, radius, hits)
		for i = 1, count do
			ctx.DealDamage(hits[i], level.Damage, weapon.Source)
		end
		ctx.SpawnEffect({ EffectId = "SpiritPulse", Position = origin, Radius = radius })
		return true
	end,
})
