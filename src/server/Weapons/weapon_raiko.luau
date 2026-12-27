--!strict
-- Raiko (Hornet evrimi): en yakın düşmana Projectiles + ProjectileCount füze. İlk çarptığı düşmanda Area
-- yarıçapında (Area statı büyütür) patlar: içindeki herkes bir kez Damage alır ve zehirlenir.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Types = require(ReplicatedStorage.Shared.Types)
local Targeting = require(ServerScriptService.Server.Core.Targeting)
local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)
local applyDot = require(script.Parent._Dot)

local SPREAD = math.rad(14) -- iki füze arasındaki açı (görsel düzen)
local HIT_RADIUS = 1
local NO_BOUNCE = -math.huge -- Bounces statı eklense de füze sekmez (her sekmede yeniden patlardı)

local hits: { Types.Mob } = {} -- tekrar kullanılan sonuç tablosu

return WeaponBase.define({
	Id = "weapon_raiko",
	Fire = function(weapon, ctx, level, stats)
		local origin = ctx.GetPlayerPosition(weapon.Owner)
		local target = origin and ctx.FindNearestMob(origin, level.Range)
		if origin == nil or target == nil then
			return false
		end
		local radius = (level.Area or 0) * (1 + (stats.Area or 0))
		local function explode(mob: Types.Mob)
			local center = mob.Position
			for i = 1, Targeting.InCircle(ctx, center, radius, hits) do
				if hits[i] ~= mob then -- çarpılan hasarı merminin kendisinden aldı
					ctx.DealDamage(hits[i], level.Damage, weapon.Source)
				end
				applyDot(weapon, ctx, level, hits[i], "HornetPoison", "PoisonMark")
			end
			ctx.SpawnEffect({ EffectId = "RaikoBlast", Position = center, Radius = radius })
			weapon:Sound(ctx, "Land")
		end
		local base = math.atan2(target.Position.Z - origin.Z, target.Position.X - origin.X)
		local count = level.Projectiles + (stats.ProjectileCount or 0)
		for i = 1, count do
			local angle = base + (i - (count + 1) / 2) * SPREAD
			ctx.SpawnProjectile({
				Origin = origin,
				Direction = Vector3.new(math.cos(angle), 0, math.sin(angle)),
				Speed = level.ProjectileSpeed or 75,
				Range = level.Range,
				Pierce = 1,
				Damage = level.Damage,
				HitRadius = HIT_RADIUS,
				VisualId = "RaikoRocket",
				Bounces = NO_BOUNCE,
				OnHit = explode,
			}, weapon.Source)
		end
		weapon:Sound(ctx, "Fire")
		return true
	end,
})
