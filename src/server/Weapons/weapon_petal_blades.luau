--!strict
-- F2-4 Petal Blades: Projectiles + ProjectileCount kadar yaprak bıçak oyuncunun çevresinde sürekli döner
-- (OrbitRadius yarıçap, OrbitSpeed tur/sn; saldırı hızı statı dönüşü hızlandırır ve HitInterval'ı kısaltır). Yaprağın Area alanına
-- (Area statı büyütür) giren mob Damage alır; aynı mob, kaç yaprağa değerse değsin, HitInterval sn'de bir vurulur
-- (Multishot'tan gelen ekstra yapraklar hasarı toplam yaprak / Projectiles oranında artırır).
-- Bu modül weapon_blossom_ring tarafından da kullanılır.
-- Yaprakların açısı sunucuda tutulur; istemci "PetalBlade" (evrimde "BlossomBlade") görsellerini kendisi döndürür (ctx.DrawOrbit).
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)
local MobHitTimer = require(script.Parent._MobHitTimer)

local EFFECT_EVERY = 0.15 -- sn; istemcideki yörüngenin ayar ve açı yenileme aralığı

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
		local spin = 2 * math.pi * (level.OrbitSpeed or 0.5) * attackSpeed -- rad/sn
		state.Angle = (state.Angle + spin * dt) % (2 * math.pi)
		local base = math.max(level.Projectiles, 1)
		local count = base + math.floor(stats.ProjectileCount or 0)
		local orbit = level.OrbitRadius or 6
		local hitRadius = (level.Area or 2) * (1 + (stats.Area or 0))
		local interval = (level.HitInterval or 0.5) / attackSpeed
		-- Multishot (ProjectileCount) ile gelen ekstra yapraklar hasarı oranla artırır (7 yaprak + 2 → ×9/7).
		-- Vuruşlar temel yaprak sayısının dizilimiyle hesaplanır, böylece kazanç saldırı hızından bağımsız
		-- kalır; ekstra yapraklar ekranda görünür.
		local damage = level.Damage * count / base
		local drawEffect = now >= state.NextEffect
		if drawEffect then
			state.NextEffect = now + EFFECT_EVERY
		end
		-- SecondOrbitRadius varsa (evrimi Blossom Ring) yapraklar iki halkaya bölünür; ikinci halka ters döner.
		local second = level.SecondOrbitRadius
		local function petalPosition(slot: number, total: number): Vector3
			local outer = if second then math.ceil(total / 2) else total
			local ringCount, index, angle, radius = outer, slot, state.Angle, orbit
			if slot >= outer and second then
				ringCount, index, angle, radius = total - outer, slot - outer, -state.Angle, second
			end
			angle += 2 * math.pi * index / ringCount
			return origin + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
		end
		local knockback = level.Knockback or 0
		for p = 0, base - 1 do
			local n = ctx.FindMobsInRadius(petalPosition(p, base), hitRadius, found)
			for i = 1, n do
				local mob = found[i]
				found[i] = nil :: any
				if MobHitTimer.Ready(state.Hits, mob, now, interval) then
					ctx.DealDamage(mob, damage, weapon.Source)
					weapon:Sound(ctx, "Fire") -- kesik; sıklığı WeaponSoundGaps belirler
					weapon:Sound(ctx, "Wind") -- kesikle aynı anda hafif rüzgar
					-- Hafif itme: oyuncudan dışarı doğru (bosslar ve itilemez moblar etkilenmez, PushMob).
					if knockback > 0 and mob.Alive then
						local away = Vector3.new(mob.Position.X - origin.X, 0, mob.Position.Z - origin.Z)
						if away.Magnitude > 1e-3 then
							ctx.PushMob(mob, away.Unit * knockback)
						end
					end
				end
			end
		end
		if drawEffect then
			local outer = if second then math.ceil(count / 2) else count
			ctx.DrawOrbit({
				EffectId = if second then "BlossomBlade" else "PetalBlade",
				Owner = weapon.Owner,
				Radius = hitRadius,
				Angle = state.Angle,
				Spin = spin,
				Count = outer,
				OrbitRadius = orbit,
				SecondCount = count - outer,
				SecondOrbitRadius = second or 0,
			})
		end
		MobHitTimer.Prune(state.Hits, now)
		return false
	end,
})
