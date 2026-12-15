--!strict
-- F4-4 evrimi Supernova: Cooldown sn'de bir, Range içindeki rastgele Projectiles + ProjectileCount kadar düşmanın
-- yanında (STAR_OFFSET içinde) kan yıldızı çıkar. Yıldız Delay sn sonra patlar: Area yarıçapındaki (Area statı
-- büyütür) moblar Damage alır. Can çalma DealDamage'de (DamageSource'a LifeSteal yazılır), Bloodshot gibi.
-- Düşman yıldızdan azsa kalan yıldızlar aynı düşmanlara çıkar. Menzilde düşman yoksa yıldız çıkmaz, bekleme başlamaz. İstemciye "BloodStar" ve "BloodNova" efekti gider.
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)

local STAR_OFFSET = 2 -- yıldızın düşmandan en fazla uzaklığı (stud; görsel düzen)
local EFFECT_EVERY = 0.2 -- yıldız görselinin yenilenme aralığı (sn)

type Star = { Position: Vector3, ExplodeAt: number }
type State = { Stars: { Star }, NextCast: number, NextEffect: number }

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
			state = { Stars = {}, NextCast = now, NextEffect = now }
			states[weapon] = state
		end
		weapon.Source.LifeSteal = level.LifeSteal
		weapon.Source.LifeStealPerSecond = level.LifeStealPerSecond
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
					local angle = rng:NextNumber() * 2 * math.pi
					local offset = rng:NextNumber() * STAR_OFFSET
					local p = found[pick].Position
					table.insert(stars, {
						Position = Vector3.new(
							p.X + math.cos(angle) * offset,
							origin.Y,
							p.Z + math.sin(angle) * offset
						),
						ExplodeAt = now + (level.Delay or 0.8),
					})
				end
				state.NextCast = now + level.Cooldown / math.max(1 + (stats.AttackSpeed or 0), 0.1)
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
			if now >= star.ExplodeAt then
				local count = ctx.FindMobsInRadius(star.Position, radius, found)
				for i = 1, count do
					ctx.DealDamage(found[i], level.Damage, weapon.Source)
					found[i] = nil :: any
				end
				ctx.SpawnEffect({ EffectId = "BloodNova", Position = star.Position, Radius = radius })
				table.remove(stars, s)
			elseif drawEffect then
				ctx.SpawnEffect({ EffectId = "BloodStar", Position = star.Position, Radius = radius })
			end
		end
		return false
	end,
})
