--!strict
-- F2-4 Sand Tornado: Cooldown sn'de bir Projectiles + ProjectileCount kadar hortum oyuncudan çıkar. İlki en yakın
-- moba, diğerleri eşit açılarla etrafa gider. Hortum Duration sn boyunca ProjectileSpeed ile hafif zikzak çizerek
-- (ZigzagWidth, ZigzagTime) uzaklaşır; oyuncuyu takip etmez. PullRadius içindeki mobları PullSpeed ile kendine çeker,
-- Area alanındaki mob Damage alır ve SlowDuration sn Slow oranında yavaşlar (Area statı iki alanı da büyütür;
-- bosslar ve Giant Demon çekilmez, yavaşlamaz). Aynı mob, kaç hortuma değerse değsin, HitInterval sn'de bir vurulur
-- (saldırı hızı statı bu aralığı da kısaltır) ve aynı anda tek hortum tarafından çekilir.
-- Bu modül evrimi weapon_desert_storm tarafından da kullanılır.
-- Hortumlar sunucuda tutulur; istemciye "SandTornado" (evrimde "DesertStorm") efekti gider.
local ServerScriptService = game:GetService("ServerScriptService")

local EffectTrack = require(ServerScriptService.Server.Core.EffectTrack)
local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)
local MobHitTimer = require(script.Parent._MobHitTimer)

local EFFECT_EVERY = 0.2 -- hortum görselinin yenilenme aralığı (sn)
local EFFECT_LIFE = 0.4 -- yenilenmeyen görselin ömrü (sn)
local PULL_STOP = 1 -- stud: mob hortumun merkezine bundan yakınsa çekilmez (titremesin)

type Tornado = {
	Origin: Vector3, -- çıktığı nokta
	Direction: Vector3, -- gidiş yönü (XZ, birim)
	Side: number, -- zikzağın ilk açıldığı yan (1 ya da -1)
	Start: number,
	Until: number,
	Track: number, -- görselin takip numarası
}
type State = {
	Tornadoes: { Tornado },
	NextCast: number,
	LastUpdate: number,
	NextEffect: number,
	Hits: MobHitTimer.Timer,
}

local rng = Random.new()
local states: { [any]: State } = setmetatable({}, { __mode = "k" }) :: any
local found = {} -- FindMobsInRadius sonuç tablosu (tekrar kullanılır)
local pulled: { [number]: boolean } = {} -- bu tick'te çekilen moblar (Uid; tekrar kullanılır)

return WeaponBase.define({
	Id = "weapon_sand_tornado",
	Fire = function(weapon, ctx, level, stats)
		local origin = ctx.GetPlayerPosition(weapon.Owner)
		if origin == nil then
			return false
		end
		local now = ctx.Now()
		local state = states[weapon]
		if state == nil then
			state = { Tornadoes = {}, NextCast = now, LastUpdate = now, NextEffect = now, Hits = MobHitTimer.new() }
			states[weapon] = state
		end
		local dt = math.clamp(now - state.LastUpdate, 0, 1)
		state.LastUpdate = now
		local tornadoes = state.Tornadoes
		local effectId = if weapon.Id == "weapon_desert_storm" then "DesertStorm" else "SandTornado"
		local attackSpeed = math.max(1 + (stats.AttackSpeed or 0), 0.1)
		local speed = level.ProjectileSpeed or 10
		local duration = level.Duration or 3

		if now >= state.NextCast then
			local count = level.Projectiles + (stats.ProjectileCount or 0)
			local base = rng:NextNumber() * 2 * math.pi
			local target = ctx.FindNearestMob(origin, speed * duration)
			if target then
				base = math.atan2(target.Position.Z - origin.Z, target.Position.X - origin.X)
			end
			for i = 0, count - 1 do
				local angle = base + 2 * math.pi * i / count
				table.insert(tornadoes, {
					Origin = origin,
					Direction = Vector3.new(math.cos(angle), 0, math.sin(angle)),
					Side = if rng:NextNumber() < 0.5 then 1 else -1,
					Start = now,
					Until = now + duration,
					Track = EffectTrack.Next(effectId),
				})
			end
			weapon:Sound(ctx, "Fire")
			state.NextCast = now + level.Cooldown / attackSpeed
		end
		if #tornadoes == 0 then
			return false
		end

		local areaScale = 1 + (stats.Area or 0)
		local hitRadius = (level.Area or 5) * areaScale
		local pullRadius = math.max((level.PullRadius or 0) * areaScale, hitRadius)
		local pullStep = (level.PullSpeed or 0) * dt
		local zigzagWidth = level.ZigzagWidth or 0
		local zigzagSpin = 2 * math.pi / math.max(level.ZigzagTime or 1, 0.1)
		local interval = (level.HitInterval or 0.5) / attackSpeed
		local slowFactor = 1 - (level.Slow or 0)
		local slowDuration = level.SlowDuration or 1
		local drawEffect = now >= state.NextEffect
		if drawEffect then
			state.NextEffect = now + EFFECT_EVERY
		end
		table.clear(pulled)
		for t = #tornadoes, 1, -1 do
			local tornado = tornadoes[t]
			if now >= tornado.Until then
				table.remove(tornadoes, t)
				continue
			end
			local age = now - tornado.Start
			local direction = tornado.Direction
			local side = math.sin(age * zigzagSpin) * zigzagWidth * tornado.Side
			local position = tornado.Origin
				+ direction * (speed * age)
				+ Vector3.new(-direction.Z * side, 0, direction.X * side)
			local count = ctx.FindMobsInRadius(position, pullRadius, found)
			for i = 1, count do
				local mob = found[i]
				found[i] = nil :: any
				local dx, dz = position.X - mob.Position.X, position.Z - mob.Position.Z
				local distance = math.sqrt(dx * dx + dz * dz)
				if distance <= hitRadius and MobHitTimer.Ready(state.Hits, mob, now, interval) then
					ctx.DealDamage(mob, level.Damage, weapon.Source)
					if slowFactor < 1 then
						ctx.SlowMob(mob, slowFactor, slowDuration)
					end
				end
				if pullStep > 0 and distance > PULL_STOP and not pulled[mob.Uid] then
					pulled[mob.Uid] = true
					local step = math.min(pullStep, distance - PULL_STOP) / distance
					ctx.PushMob(mob, Vector3.new(dx * step, 0, dz * step))
				end
			end
			if drawEffect then
				-- Sonraki kayda kadarki ortalama yan hız: istemci düz çizdiği için anlık hız eğrinin dışına taşar.
				local nextSide = math.sin((age + EFFECT_EVERY) * zigzagSpin) * zigzagWidth * tornado.Side
				local sway = (nextSide - side) / EFFECT_EVERY
				ctx.SpawnEffect({
					EffectId = effectId,
					Position = position,
					Radius = hitRadius,
					Velocity = direction * speed + Vector3.new(-direction.Z * sway, 0, direction.X * sway),
					Duration = math.min(EFFECT_LIFE, tornado.Until - now),
					Track = tornado.Track,
				})
			end
		end
		MobHitTimer.Prune(state.Hits, now)
		return false
	end,
})
