--!strict
-- ÖRNEK silah: en yakın moba doğru yelpaze şeklinde kunai fırlatır.
-- Mermiler sunucuda simüle edilir (ctx.SpawnProjectile), istemci sadece "Kunai" görselini çizer.
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)

local SPREAD = math.rad(12) -- iki kunai arasındaki açı (görsel düzen, denge değeri değil)
local HIT_RADIUS = 1

return WeaponBase.define({
	Id = "weapon_kunai",
	Fire = function(weapon, ctx, level, stats)
		local origin = ctx.GetPlayerPosition(weapon.Owner)
		if origin == nil then
			return false
		end
		local target = ctx.FindNearestMob(origin, level.Range)
		if target == nil then
			return false
		end

		local flat = Vector3.new(target.Position.X - origin.X, 0, target.Position.Z - origin.Z)
		if flat.Magnitude < 1e-3 then
			flat = Vector3.xAxis
		end
		local baseAngle = math.atan2(flat.Z, flat.X)
		local count = level.Projectiles + (stats.ProjectileCount or 0)
		local damage = level.Damage -- taban hasar; Damage statı ve krit vuruşta DealDamage'de

		for i = 1, count do
			local angle = baseAngle + (i - (count + 1) / 2) * SPREAD
			ctx.SpawnProjectile({
				Origin = origin,
				Direction = Vector3.new(math.cos(angle), 0, math.sin(angle)),
				Speed = level.ProjectileSpeed or 80,
				Range = level.Range,
				Pierce = level.Pierce or 1,
				Damage = damage,
				HitRadius = HIT_RADIUS,
				VisualId = "Kunai",
			}, weapon.Source)
		end
		weapon:Sound(ctx, "Fire")
		return true
	end,
})
