--!strict
-- F4-4 evrimi Supernova: Cooldown sn'de bir, Range içindeki rastgele Projectiles + ProjectileCount kadar düşmanın
-- gövdesinde kan yıldızı çıkar ve onunla gider (Osman). Yıldız Delay sn sonra patlar: Area yarıçapındaki (Area statı
-- büyütür) moblar Damage alır. Can çalma DealDamage'de (DamageSource'a LifeSteal yazılır), Bloodshot gibi.
-- Ayrıca Bloodshot'ın serisi (Burst* alanları): BurstCooldown dolunca BurstRange içinde düşman varsa
-- BurstCount + ProjectileCount mermi, BurstInterval arayla en yakın düşmana; seri ve yıldız ayrı sayaçla.
-- Düşman yıldızdan azsa kalan yıldızlar aynı düşmanlara çıkar. Menzilde düşman yoksa yıldız çıkmaz, bekleme başlamaz. İstemciye "BloodStar" ve "BloodNova" efekti gider.
local ServerScriptService = game:GetService("ServerScriptService")

local EffectTrack = require(ServerScriptService.Server.Core.EffectTrack)
local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)
local Types = require(game:GetService("ReplicatedStorage").Shared.Types)

local EFFECT_EVERY = 0.1 -- yıldız görselinin yenilenme aralığı (sn)
local EFFECT_LIFE = 0.25 -- yenilenmeyen görselin ömrü (sn)
local SHOT_HIT_RADIUS = 1 -- seri mermisi (Bloodshot ile aynı)

type Star = {
	Mob: Types.Mob,
	Uid: number, -- mob tablosu havuzdan yeniden kullanılır; Uid değiştiyse yıldız olduğu yerde kalır
	Position: Vector3,
	Drawn: Vector3, -- son gönderilen yer ve anı
	DrawnAt: number,
	ExplodeAt: number,
	Track: number,
}
type State = {
	Stars: { Star },
	NextCast: number,
	NextEffect: number,
	Bursting: boolean,
	Remaining: number,
	NextShot: number,
	NextBurst: number,
}

local rng = Random.new()
local states: { [any]: State } = setmetatable({}, { __mode = "k" }) :: any
local found = {} -- FindMobsInRadius sonuç tablosu (tekrar kullanılır)

return WeaponBase.define({
	Id = "weapon_supernova",
	Fire = function(weapon, ctx, level, stats)
		local origin = ctx.GetPlayerPosition(weapon.Owner)
		if origin == nil then
			return false
		end
		local now = ctx.Now()
		local state = states[weapon]
		if state == nil then
			state = {
				Stars = {},
				NextCast = now,
				NextEffect = now,
				Bursting = false,
				Remaining = 0,
				NextShot = now,
				NextBurst = now,
			}
			states[weapon] = state
		end
		weapon.Source.LifeSteal = level.LifeSteal
		weapon.Source.LifeStealPerSecond = level.LifeStealPerSecond
		local attackSpeed = math.max(1 + (stats.AttackSpeed or 0), 0.1)

		-- Bloodshot serisi (weapon_bloodshot ile aynı kurallar).
		local burstCount = level.BurstCount
		if burstCount then
			local burstRange = level.BurstRange or level.Range
			if not state.Bursting and now >= state.NextBurst and ctx.FindNearestMob(origin, burstRange) then
				state.Bursting = true
				state.Remaining = burstCount + (stats.ProjectileCount or 0)
				state.NextShot = now
			end
			if state.Bursting then
				while state.Remaining > 0 and now >= state.NextShot do
					local target = ctx.FindNearestMob(origin, burstRange)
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
						Range = burstRange,
						Pierce = level.Pierce or 1,
						Damage = level.BurstDamage or level.Damage,
						HitRadius = SHOT_HIT_RADIUS,
						VisualId = "BloodShot",
					}, weapon.Source)
					weapon:Sound(ctx, "Fire")
					state.Remaining -= 1
					state.NextShot += level.BurstInterval or 0.08
				end
				if state.Remaining <= 0 then
					state.Bursting = false
					state.NextBurst = now + (level.BurstCooldown or level.Cooldown) / attackSpeed
				end
			end
		end

		local stars = state.Stars
		local radius = (level.Area or 6) * (1 + (stats.Area or 0))

		if now >= state.NextCast then
			local count = ctx.FindMobsInRadius(origin, level.Range, found)
			if count > 0 then
				local wanted = level.Projectiles + (stats.ProjectileCount or 0)
				-- Rastgele seçim: önce tekrarsız (found'un başını karıştırır); düşman yıldızdan azsa
				-- kalan yıldızlar seçilen düşmanlara tekrar çıkar (tek bossa da hepsi vurur).
				for i = 1, wanted do
					local pick = i
					if i <= count then
						local j = rng:NextInteger(i, count)
						found[i], found[j] = found[j], found[i]
					else
						pick = rng:NextInteger(1, count)
					end
					local mob = found[pick]
					local position = Vector3.new(mob.Position.X, origin.Y, mob.Position.Z)
					table.insert(stars, {
						Mob = mob,
						Uid = mob.Uid,
						Position = position,
						Drawn = position,
						DrawnAt = now,
						ExplodeAt = now + (level.Delay or 0.8),
						Track = EffectTrack.Next("BloodStar"),
					})
				end
				state.NextCast = now + level.Cooldown / attackSpeed
			end
			for i = 1, count do
				found[i] = nil :: any
			end
		end

		local drawEffect = now >= state.NextEffect
		if drawEffect then
			state.NextEffect = now + EFFECT_EVERY
		end
		for s = #stars, 1, -1 do
			local star = stars[s]
			local mob = star.Mob
			if mob.Alive and mob.Uid == star.Uid then
				star.Position = Vector3.new(mob.Position.X, star.Position.Y, mob.Position.Z)
			end
			if now >= star.ExplodeAt then
				local count = ctx.FindMobsInRadius(star.Position, radius, found)
				for i = 1, count do
					ctx.DealDamage(found[i], level.Damage, weapon.Source)
					found[i] = nil :: any
				end
				ctx.SpawnEffect({ EffectId = "BloodNova", Position = star.Position, Radius = radius })
				weapon:Sound(ctx, "Star")
				table.remove(stars, s)
			elseif drawEffect then
				ctx.SpawnEffect({
					EffectId = "BloodStar",
					Position = star.Position,
					Radius = radius,
					Velocity = (star.Position - star.Drawn) / math.max(now - star.DrawnAt, EFFECT_EVERY),
					Duration = math.min(EFFECT_LIFE, star.ExplodeAt - now),
					Track = star.Track,
				})
				star.Drawn, star.DrawnAt = star.Position, now
			end
		end
		return false
	end,
})
