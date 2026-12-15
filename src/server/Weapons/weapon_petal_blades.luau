--!strict
-- F2-4 Petal Blades: Projectiles + ProjectileCount kadar yaprak bıçak oyuncunun çevresinde sürekli döner
-- (OrbitRadius yarıçap, OrbitSpeed tur/sn; saldırı hızı statı dönüşü hızlandırır ve HitInterval'ı kısaltır). Yaprağın Area alanına
-- (Area statı büyütür) giren mob Damage alır; aynı mob, kaç yaprağa değerse değsin, HitInterval sn'de bir vurulur
-- (Multishot'tan gelen ekstra yapraklar bu aralığı Projectiles / toplam yaprak oranında kısaltır).
-- Bu modül weapon_blossom_ring tarafından da kullanılır.
-- Yapraklar sunucuda tutulur; istemciye "PetalBlade" efekti gider.
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)
local MobHitTimer = require(script.Parent._MobHitTimer)

local EFFECT_EVERY = 0.15 -- yaprak görselinin yenilenme aralığı (sn; istemcide efekt 0.35 sn yaşar)

type State = { Angle: number, LastUpdate: number, NextEffect: number, Hits: MobHitTimer.Timer }

local states: { [any]: State } = setmetatable({}, { __mode = "k" }) :: any
local found = {} -- FindMobsInRadius sonuç tablosu (tekrar kullanılır)

return WeaponBase.define({
	Id = "weapon_petal_blades",
	Fire = function(weapon, ctx, level, stats)
		local origin = ctx.GetPlayerPosition(weapon.Owner)
		if origin == nil then
			return false
		end
		local now = ctx.Now()
		local state = states[weapon]
		if state == nil then
			state = { Angle = 0, LastUpdate = now, NextEffect = now, Hits = MobHitTimer.new() }
			states[weapon] = state
		end
		local dt = math.clamp(now - state.LastUpdate, 0, 1)
		state.LastUpdate = now

		local attackSpeed = math.max(1 + (stats.AttackSpeed or 0), 0.1)
		state.Angle = (state.Angle + 2 * math.pi * (level.OrbitSpeed or 0.5) * attackSpeed * dt) % (2 * math.pi)
		local count = level.Projectiles + (stats.ProjectileCount or 0)
		local orbit = level.OrbitRadius or 6
		local hitRadius = (level.Area or 1.5) * (1 + (stats.Area or 0))
		-- Multishot (ProjectileCount) ile gelen her ekstra yaprak vuruş aralığını oranla kısaltır:
		-- 7 yaprak + 2 → aralık 7/9 (DPS ×1.29). Temel yaprak sayısında denge değişmez.
		local interval = (level.HitInterval or 0.5) / attackSpeed * level.Projectiles / math.max(count, 1)
		local drawEffect = now >= state.NextEffect
		if drawEffect then
			state.NextEffect = now + EFFECT_EVERY
		end
		-- SecondOrbitRadius varsa (evrimi Blossom Ring) yapraklar iki halkaya bölünür; ikinci halka ters döner.
		local second = level.SecondOrbitRadius
		local outer = if second then math.ceil(count / 2) else count
		for p = 0, count - 1 do
			local ringCount, index, angle, radius = outer, p, state.Angle, orbit
			if p >= outer and second then
				ringCount, index, angle, radius = count - outer, p - outer, -state.Angle, second
			end
			angle += 2 * math.pi * index / ringCount
			local position = origin + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
			local n = ctx.FindMobsInRadius(position, hitRadius, found)
			for i = 1, n do
				local mob = found[i]
				found[i] = nil :: any
				if MobHitTimer.Ready(state.Hits, mob, now, interval) then
					ctx.DealDamage(mob, level.Damage, weapon.Source)
				end
			end
			if drawEffect then
				ctx.SpawnEffect({ EffectId = "PetalBlade", Position = position, Radius = hitRadius })
			end
		end
		MobHitTimer.Prune(state.Hits, now)
		return false
	end,
})
