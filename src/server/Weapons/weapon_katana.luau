--!strict
-- F1-2 Katana: oyuncunun baktığı yöne ortalı, Angle derecelik yay içindeki moblara anlık hasar.
-- Mermi yok: yarıçaptaki moblar FindMobsInRadius ile bulunur, açıya göre süzülür; istemciye sadece efekt gider.
-- Yayın içinde mob yoksa ateşlemez (bekleme başlamaz), yani boşa sallamaz.
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)

local hits = {} -- tekrar kullanılan sonuç tablosu
local inArc = {} -- yayın içine düşen moblar (tekrar kullanılır)

return WeaponBase.define({
	Id = "weapon_katana",
	Fire = function(weapon, ctx, level, stats)
		local origin = ctx.GetPlayerPosition(weapon.Owner)
		if origin == nil then
			return false
		end
		local facing = ctx.GetPlayerFacing(weapon.Owner) or Vector3.zAxis
		local radius = level.Range * (1 + (stats.Area or 0))
		-- Yarım açının kosinüsü: yön ile mob yönü arasındaki açı bundan küçükse mob yayın içindedir.
		local minCos = math.cos(math.rad((level.Angle or 360) / 2))

		local count = ctx.FindMobsInRadius(origin, radius, hits)
		local n = 0
		for i = 1, count do
			local mob = hits[i]
			local dx, dz = mob.Position.X - origin.X, mob.Position.Z - origin.Z
			local distance = math.sqrt(dx * dx + dz * dz)
			-- Oyuncunun tam üstündeki mob her zaman vurulur.
			if distance < 1e-3 or (dx * facing.X + dz * facing.Z) / distance >= minCos then
				n += 1
				inArc[n] = mob
			end
		end
		if n == 0 then
			return false
		end
		for i = 1, n do
			ctx.DealDamage(inArc[i], level.Damage, weapon.Source)
			inArc[i] = nil
		end
		-- Efekt şimdilik yön bilgisi taşımaz (EffectSpec'te sadece konum + yarıçap var);
		-- yayın ortasına çizilir ki görsel vuruşun olduğu tarafta çıksın.
		ctx.SpawnEffect({
			EffectId = "ArcSlash",
			Position = origin + facing * (radius * 0.5),
			Radius = radius * 0.5,
			Anchor = weapon.Owner,
		})
		weapon:Sound(ctx, "Fire")
		return true
	end,
})
