--!strict
-- ÖRNEK evrim silahı: oyuncunun etrafına her yöne kunai yağdırır, hedef gerektirmez.
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)

local HIT_RADIUS = 1

return WeaponBase.define({
	Id = "weapon_kunai_storm",
	Fire = function(weapon, ctx, level, stats)
		local origin = ctx.GetPlayerPosition(weapon.Owner)
		if origin == nil then
			return false
		end
		local count = level.Projectiles + (stats.ProjectileCount or 0)
		local damage = level.Damage -- taban hasar; Damage statı ve krit vuruşta DealDamage'de
		local offset = ctx.Now() -- her atışta yelpazeyi biraz döndür
		for i = 1, count do
			local angle = offset + (i / count) * math.pi * 2
			ctx.SpawnProjectile({
				Origin = origin,
				Direction = Vector3.new(math.cos(angle), 0, math.sin(angle)),
				Speed = level.ProjectileSpeed or 110,
				Range = level.Range,
				Pierce = level.Pierce or 1,
				Damage = damage,
				HitRadius = HIT_RADIUS,
				VisualId = "Kunai",
			}, weapon.Source)
		end
		return true
	end,
})
