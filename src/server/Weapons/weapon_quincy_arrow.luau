--!strict
-- Quincy Arrow (oyunda Lichtpfeil): Range içindeki en yüksek canlı düşmana (boss her zaman önce) delmeyen bir ok.
-- Ok sadece hedefine çarpar, yoldaki diğer moblardan geçer (Ekin). ProjectileCount statının ek okları sıradaki en
-- yüksek canlı düşmanlara gider; tek hedef varsa hepsi ona (_ToughestShots, Ekin).
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)
local ArrowCharge = require(script.Parent._ArrowCharge)
local Types = require(game:GetService("ReplicatedStorage").Shared.Types)
local ToughestShots = require(script.Parent._ToughestShots)

local HIT_RADIUS = 1

return WeaponBase.define({
	Id = "weapon_quincy_arrow",
	Charge = function(weapon, ctx, level, stats)
		ArrowCharge.Show(weapon, ctx, level, stats, "QuincyDraw")
	end,
	Fire = function(weapon, ctx, level, stats)
		local origin = ctx.GetPlayerPosition(weapon.Owner)
		if origin == nil then
			return false
		end
		local arrows = level.Projectiles + (stats.ProjectileCount or 0)
		local function onHit(_mob: Types.Mob)
			weapon:Sound(ctx, "Hit")
		end
		local fired = ToughestShots(ctx, origin, level.Range, arrows, function(from, direction, target)
			ctx.SpawnProjectile({
				Origin = from,
				Direction = direction,
				Speed = level.ProjectileSpeed or 140,
				Range = level.Range + 5, -- yandan çıkan ok da menzilin ucundaki hedefe yetişir
				Pierce = level.Pierce or 1,
				Damage = level.Damage, -- taban hasar; Damage statı ve krit DealDamage'de
				HitRadius = HIT_RADIUS,
				VisualId = "QuincyArrow",
				OnlyTargetUid = target.Uid,
				OnHit = onHit,
			}, weapon.Source)
		end)
		if not fired then
			return false -- hedef yok: bekleme başlamaz
		end
		ArrowCharge.Fired(weapon, ctx, origin, "QuincyDraw")
		weapon:Sound(ctx, "Fire")
		return true
	end,
})
