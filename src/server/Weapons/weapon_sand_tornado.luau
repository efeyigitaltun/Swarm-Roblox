--!strict
-- F2-4 Sand Tornado: Cooldown sn'de bir Projectiles + ProjectileCount kadar hortum çıkar (eşit açılarla).
-- Hortumlar Duration sn boyunca oyuncunun çevresinde OrbitRadius yarıçapında OrbitSpeed tur/sn döner ve
-- oyuncuyu takip eder. Hortumun Area alanındaki (Area statı büyütür) mob Damage alır ve SlowDuration sn
-- Slow oranında yavaşlar. Permanent ise (evrimi Desert Storm) hortumlar hiç kaybolmaz, Cooldown kullanılmaz.
-- Bu modül weapon_desert_storm tarafından da kullanılır. Aynı mob, kaç hortuma değerse değsin, HitInterval sn'de bir vurulur
-- (saldırı hızı statı bu aralığı da kısaltır).
-- Hortumlar sunucuda tutulur; istemciye "SandTornado" efekti gider.
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)
local MobHitTimer = require(script.Parent._MobHitTimer)

local EFFECT_EVERY = 0.2 -- hortum görselinin yenilenme aralığı (sn; istemcide efekt 0.35 sn yaşar)
local PERMANENT_SOUND_EVERY = 4.8 -- sn; kalıcı hortum sesinin tekrarı (Desert Storm dosyası sessiz başı atlanınca ~4.9 sn)

type Tornado = { Angle: number, Until: number }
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

		if level.Permanent then
			-- Evrim Desert Storm: hortumlar hiç kaybolmaz; sayı değişince (ya da evrimden kalan süreli
			-- hortumlar varsa) eşit açılarla yeniden dizilir.
			local count = level.Projectiles + (stats.ProjectileCount or 0)
			if #tornadoes ~= count or (tornadoes[1] and tornadoes[1].Until ~= math.huge) then
				local base = if tornadoes[1] then tornadoes[1].Angle else 0
				table.clear(tornadoes)
				for i = 0, count - 1 do
					table.insert(tornadoes, { Angle = base + 2 * math.pi * i / count, Until = math.huge })
				end
			end
			-- Kalıcı hortumların sesi: dosya bitince yeniden (rüzgâr hiç susmaz ama üst üste binmez).
			if now >= state.NextCast then
				weapon:Sound(ctx, "Fire")
				state.NextCast = now + PERMANENT_SOUND_EVERY
			end
		elseif now >= state.NextCast then
			local count = level.Projectiles + (stats.ProjectileCount or 0)
			local base = rng:NextNumber() * 2 * math.pi
			for i = 0, count - 1 do
				table.insert(tornadoes, { Angle = base + 2 * math.pi * i / count, Until = now + (level.Duration or 3) })
			end
			weapon:Sound(ctx, "Fire")
			state.NextCast = now + level.Cooldown / math.max(1 + (stats.AttackSpeed or 0), 0.1)
		end
		if #tornadoes == 0 then
			return false
		end

		local orbit = level.OrbitRadius or 7
		local spin = 2 * math.pi * (level.OrbitSpeed or 0.5) * dt
		local hitRadius = (level.Area or 5) * (1 + (stats.Area or 0))
		local interval = (level.HitInterval or 0.5) / math.max(1 + (stats.AttackSpeed or 0), 0.1)
		local slowFactor = 1 - (level.Slow or 0)
		local slowDuration = level.SlowDuration or 1
		local drawEffect = now >= state.NextEffect
		if drawEffect then
			state.NextEffect = now + EFFECT_EVERY
		end
		for t = #tornadoes, 1, -1 do
			local tornado = tornadoes[t]
			if now >= tornado.Until then
				table.remove(tornadoes, t)
				continue
			end
			tornado.Angle += spin
			local position = origin + Vector3.new(math.cos(tornado.Angle) * orbit, 0, math.sin(tornado.Angle) * orbit)
			local count = ctx.FindMobsInRadius(position, hitRadius, found)
			for i = 1, count do
				local mob = found[i]
				found[i] = nil :: any
				if MobHitTimer.Ready(state.Hits, mob, now, interval) then
					ctx.DealDamage(mob, level.Damage, weapon.Source)
					if slowFactor < 1 then
						ctx.SlowMob(mob, slowFactor, slowDuration)
					end
				end
			end
			if drawEffect then
				ctx.SpawnEffect({ EffectId = "SandTornado", Position = position, Radius = hitRadius })
			end
		end
		MobHitTimer.Prune(state.Hits, now)
		return false
	end,
})
