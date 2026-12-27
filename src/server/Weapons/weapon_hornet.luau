--!strict
-- Hornet: en yakın düşmanlara Projectiles + ProjectileCount diken, her biri doğrudan bir düşmana (_AimedShots); diken Pierce düşmanı deler ve hepsini zehirler.
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)
local aimedShots = require(script.Parent._AimedShots)
local applyDot = require(script.Parent._Dot)

local HIT_RADIUS = 0.8

return WeaponBase.define({
	Id = "weapon_hornet",
	Fire = function(weapon, ctx, level, stats)
		local origin = ctx.GetPlayerPosition(weapon.Owner)
		if origin == nil then
			return false
		end
		local count = level.Projectiles + (stats.ProjectileCount or 0)
		local fired = aimedShots(ctx, origin, level.Range, count, function(from, direction)
			ctx.SpawnProjectile({
				Origin = from,
				Direction = direction,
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
		end)
		if fired then
			weapon:Sound(ctx, "Fire")
		end
		return fired
	end,
})
