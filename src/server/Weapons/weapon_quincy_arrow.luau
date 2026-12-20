--!strict
-- Quincy Arrow: Range içindeki en yüksek canlı düşmana (boss her zaman önce) tek, delmeyen bir ok.
-- Ok sadece hedefine çarpar, yoldaki diğer moblardan geçer (Ekin). ProjectileCount statı aynı hedefe hafif
-- yelpazeyle ek ok ekler.
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Types = require(game:GetService("ReplicatedStorage").Shared.Types)

local SPREAD = math.rad(4) -- ek oklar arası açı (görsel düzen)
local HIT_RADIUS = 1
local found = {} -- FindMobsInRadius sonuç tablosu (tekrar kullanılır)

return WeaponBase.define({
	Id = "weapon_quincy_arrow",
	Fire = function(weapon, ctx, level, stats)
		local origin = ctx.GetPlayerPosition(weapon.Owner)
		if origin == nil then
			return false
		end
		local count = ctx.FindMobsInRadius(origin, level.Range, found)
		local target: Types.Mob? = nil
		local bestBoss, bestHealth = false, -math.huge
		for i = 1, count do
			local mob = found[i]
			local isBoss = Config.Bosses[mob.TypeId] ~= nil
			if mob.Alive and ((isBoss and not bestBoss) or (isBoss == bestBoss and mob.Health > bestHealth)) then
				target, bestBoss, bestHealth = mob, isBoss, mob.Health
			end
			found[i] = nil :: any
		end
		if target == nil then
			return false -- hedef yok: bekleme başlamaz
		end

		local flat = Vector3.new(target.Position.X - origin.X, 0, target.Position.Z - origin.Z)
		if flat.Magnitude < 1e-3 then
			flat = Vector3.xAxis
		end
		local baseAngle = math.atan2(flat.Z, flat.X)
		local arrows = level.Projectiles + (stats.ProjectileCount or 0)
		local function onHit(_mob: Types.Mob)
			weapon:Sound(ctx, "Hit")
		end
		for i = 1, arrows do
			local angle = baseAngle + (i - (arrows + 1) / 2) * SPREAD
			ctx.SpawnProjectile({
				Origin = origin,
				Direction = Vector3.new(math.cos(angle), 0, math.sin(angle)),
				Speed = level.ProjectileSpeed or 140,
				Range = level.Range,
				Pierce = level.Pierce or 1,
				Damage = level.Damage, -- taban hasar; Damage statı ve krit DealDamage'de
				HitRadius = HIT_RADIUS,
				VisualId = "QuincyArrow",
				OnlyTargetUid = target.Uid,
				OnHit = onHit,
			}, weapon.Source)
		end
		weapon:Sound(ctx, "Fire")
		return true
	end,
})
