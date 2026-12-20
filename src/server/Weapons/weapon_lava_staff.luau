--!strict
-- Lava Staff: Cooldown sn'de bir Range içindeki rastgele düşmanların konumuna lav topu atar. Top sadece görsel
-- uçar (NoHit); varış anında Area yarıçapında patlar ve Duration sn yanan birikinti bırakır (HitInterval sn'de
-- bir BurnDamage). Düşman toptan azsa kalan toplar aynı düşmanlara gider. Menzilde düşman yoksa atmaz.
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)
local Types = require(game:GetService("ReplicatedStorage").Shared.Types)

local EFFECT_EVERY = 0.2 -- birikinti görselinin yenilenme aralığı (sn)

type Ball = { Position: Vector3, LandAt: number }
type Pool = { Position: Vector3, EndsAt: number, NextTick: number }
type State = { Balls: { Ball }, Pools: { Pool }, NextCast: number, NextEffect: number }

local rng = Random.new()
local states: { [any]: State } = setmetatable({}, { __mode = "k" }) :: any
local found = {} -- FindMobsInRadius sonuç tablosu (tekrar kullanılır)

local function hitArea(
	ctx: Types.Context,
	position: Vector3,
	radius: number,
	damage: number,
	source: Types.DamageSource
)
	local count = ctx.FindMobsInRadius(position, radius, found)
	for i = 1, count do
		ctx.DealDamage(found[i], damage, source)
		found[i] = nil :: any
	end
end

return WeaponBase.define({
	Id = "weapon_lava_staff",
	Fire = function(weapon, ctx, level, stats)
		local origin = ctx.GetPlayerPosition(weapon.Owner)
		if origin == nil then
			return false
		end
		local now = ctx.Now()
		local state = states[weapon]
		if state == nil then
			state = { Balls = {}, Pools = {}, NextCast = now, NextEffect = now }
			states[weapon] = state
		end
		local radius = (level.Area or 5) * (1 + (stats.Area or 0))
		local speed = math.max(level.ProjectileSpeed or 45, 1)

		if now >= state.NextCast then
			local count = ctx.FindMobsInRadius(origin, level.Range, found)
			if count > 0 then
				local wanted = level.Projectiles + (stats.ProjectileCount or 0)
				for i = 1, wanted do
					local pick = i
					if i <= count then
						local j = rng:NextInteger(i, count)
						found[i], found[j] = found[j], found[i]
					else
						pick = rng:NextInteger(1, count)
					end
					local p = found[pick].Position
					local target = Vector3.new(p.X, origin.Y, p.Z)
					local flat = target - origin
					local distance = flat.Magnitude
					local direction = if distance > 1e-3 then flat / distance else Vector3.xAxis
					ctx.SpawnProjectile({
						Origin = origin,
						Direction = direction,
						Speed = speed,
						Range = math.max(distance, 0.1),
						Pierce = 1,
						Damage = 0,
						HitRadius = 0,
						VisualId = "LavaBall",
						NoHit = true,
					}, weapon.Source)
					table.insert(state.Balls, { Position = target, LandAt = now + distance / speed })
					weapon:Sound(ctx, "Fire")
				end
				state.NextCast = now + level.Cooldown / math.max(1 + (stats.AttackSpeed or 0), 0.1)
			end
			for i = 1, count do
				found[i] = nil :: any
			end
		end

		local balls, pools = state.Balls, state.Pools
		for b = #balls, 1, -1 do
			local ball = balls[b]
			if now >= ball.LandAt then
				hitArea(ctx, ball.Position, radius, level.Damage, weapon.Source)
				ctx.SpawnEffect({ EffectId = "LavaBurst", Position = ball.Position, Radius = radius })
				weapon:Sound(ctx, "Land")
				weapon:Sound(ctx, "Burn")
				table.insert(pools, {
					Position = ball.Position,
					EndsAt = now + (level.Duration or 2),
					NextTick = now + (level.HitInterval or 0.5),
				})
				table.remove(balls, b)
			end
		end

		local drawEffect = now >= state.NextEffect
		if drawEffect then
			state.NextEffect = now + EFFECT_EVERY
		end
		local burn = level.BurnDamage or 0
		local interval = level.HitInterval or 0.5
		for k = #pools, 1, -1 do
			local pool = pools[k]
			if now >= pool.EndsAt then
				table.remove(pools, k)
			else
				if now >= pool.NextTick then
					pool.NextTick += interval
					if burn > 0 then
						hitArea(ctx, pool.Position, radius, burn, weapon.Source)
					end
				end
				if drawEffect then
					ctx.SpawnEffect({ EffectId = "LavaPool", Position = pool.Position, Radius = radius })
				end
			end
		end
		return false
	end,
})
