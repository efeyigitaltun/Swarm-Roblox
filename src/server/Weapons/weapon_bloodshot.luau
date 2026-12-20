--!strict
-- F4-4 Bloodshot: Cooldown dolunca, Range içinde düşman varsa Projectiles + ProjectileCount mermilik seri başlar.
-- Mermiler BurstInterval sn arayla, her biri o anki en yakın düşmana atılır; düşman kalmazsa seri biter.
-- Can çalma DealDamage'de: silahın DamageSource'una LifeSteal / LifeStealPerSecond yazılır.
-- İstemciye "BloodShot" mermisi gider.
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)

local HIT_RADIUS = 1

type State = { Bursting: boolean, Remaining: number, NextShot: number, NextBurst: number }

local states: { [any]: State } = setmetatable({}, { __mode = "k" }) :: any

return WeaponBase.define({
	Id = "weapon_bloodshot",
	Fire = function(weapon, ctx, level, stats)
		local origin = ctx.GetPlayerPosition(weapon.Owner)
		if origin == nil then
			return false
		end
		local now = ctx.Now()
		local state = states[weapon]
		if state == nil then
			state = { Bursting = false, Remaining = 0, NextShot = now, NextBurst = now }
			states[weapon] = state
		end
		weapon.Source.LifeSteal = level.LifeSteal
		weapon.Source.LifeStealPerSecond = level.LifeStealPerSecond

		if not state.Bursting and now >= state.NextBurst and ctx.FindNearestMob(origin, level.Range) then
			state.Bursting = true
			state.Remaining = level.Projectiles + (stats.ProjectileCount or 0)
			state.NextShot = now
		end
		if not state.Bursting then
			return false
		end
		while state.Remaining > 0 and now >= state.NextShot do
			local target = ctx.FindNearestMob(origin, level.Range)
			if target == nil then
				state.Remaining = 0
				break
			end
			local flat = Vector3.new(target.Position.X - origin.X, 0, target.Position.Z - origin.Z)
			if flat.Magnitude < 1e-3 then
				flat = Vector3.xAxis
			end
			ctx.SpawnProjectile({
				Origin = origin,
				Direction = flat.Unit,
				Speed = level.ProjectileSpeed or 90,
				Range = level.Range,
				Pierce = level.Pierce or 1,
				Damage = level.Damage,
				HitRadius = HIT_RADIUS,
				VisualId = "BloodShot",
			}, weapon.Source)
			weapon:Sound(ctx, "Fire")
			state.Remaining -= 1
			state.NextShot += level.BurstInterval or 0.08
		end
		if state.Remaining <= 0 then
			-- Seri bitti: bekleme seri bitince başlar.
			state.Bursting = false
			state.NextBurst = now + level.Cooldown / math.max(1 + (stats.AttackSpeed or 0), 0.1)
		end
		return false
	end,
})
