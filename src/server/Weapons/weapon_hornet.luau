--!strict
-- Hornet: en yakın düşmana Projectiles + ProjectileCount diken; diken Pierce düşmanı deler ve hepsini zehirler.
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)
local applyDot = require(script.Parent._Dot)

local SPREAD = math.rad(12) -- iki diken arasındaki açı (görsel düzen)
local HIT_RADIUS = 0.8

return WeaponBase.define({
	Id = "weapon_hornet",
	Fire = function(weapon, ctx, level, stats)
		local origin = ctx.GetPlayerPosition(weapon.Owner)
		local target = origin and ctx.FindNearestMob(origin, level.Range)
		if origin == nil or target == nil then
			return false
		end
		local base = math.atan2(target.Position.Z - origin.Z, target.Position.X - origin.X)
		local count = level.Projectiles + (stats.ProjectileCount or 0)
		for i = 1, count do
			local angle = base + (i - (count + 1) / 2) * SPREAD
			ctx.SpawnProjectile({
				Origin = origin,
				Direction = Vector3.new(math.cos(angle), 0, math.sin(angle)),
				Speed = level.ProjectileSpeed or 85,
				Range = level.Range,
				Pierce = level.Pierce or 1,
				Damage = level.Damage,
				HitRadius = HIT_RADIUS,
				VisualId = "HornetStinger",
				OnHit = function(mob)
					applyDot(weapon, ctx, level, mob, "HornetPoison", "PoisonMark")
				end,
			}, weapon.Source)
		end
		weapon:Sound(ctx, "Fire")
		return true
	end,
})
