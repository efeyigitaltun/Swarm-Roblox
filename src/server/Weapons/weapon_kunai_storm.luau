--!strict
-- Kunai evosu: oyuncunun etrafına her yöne kunai yağdırır. Kunailerden FOCUS tanesi, evosuz Kunai gibi en yakın
-- düşmana dar bir yelpazeyle gider (tek hedefte evosuz Kunai'den zayıf kalmasın diye); kalanı çevreye dağılır.
-- Toplam kunai sayısı = Projectiles (+ ProjectileCount statı). Yakında düşman yoksa hepsi çevreye dağılır.
-- Bir atışta aynı bossa en fazla BossHitLimit kunai hasar verir: bossun dibinde çevreye atılanlar da isabet ediyor.
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)

local HIT_RADIUS = 1
local FOCUS = 3 -- en yakın düşmana giden kunai sayısı
local FOCUS_SPREAD = math.rad(8) -- odak kunaileri arasındaki açı (görsel düzen)

return WeaponBase.define({
	Id = "weapon_kunai_storm",
	Fire = function(weapon, ctx, level, stats)
		local origin = ctx.GetPlayerPosition(weapon.Owner)
		if origin == nil then
			return false
		end
		local count = level.Projectiles + (stats.ProjectileCount or 0)
		local damage = level.Damage -- taban hasar; Damage statı ve krit vuruşta DealDamage'de
		local offset = ctx.Now() -- hedef yoksa yelpaze her atışta biraz döner

		local volleyHits = {} -- bu atıştaki kunailerin ortak boss sayacı

		local function throw(angle: number)
			ctx.SpawnProjectile({
				Origin = origin,
				Direction = Vector3.new(math.cos(angle), 0, math.sin(angle)),
				Speed = level.ProjectileSpeed or 110,
				Range = level.Range,
				Pierce = level.Pierce or 1,
				Damage = damage,
				HitRadius = HIT_RADIUS,
				VisualId = "Kunai",
				BossHitLimit = level.BossHitLimit,
				VolleyHits = volleyHits,
			}, weapon.Source)
			weapon:Sound(ctx, "Fire")
		end

		local focus = 0
		local nearest = ctx.FindNearestMob(origin, level.Range)
		if nearest then
			local dx, dz = nearest.Position.X - origin.X, nearest.Position.Z - origin.Z
			if dx * dx + dz * dz > 1e-6 then
				offset = math.atan2(dz, dx)
				focus = math.min(FOCUS, count)
				for i = 1, focus do
					throw(offset + (i - (focus + 1) / 2) * FOCUS_SPREAD)
				end
			end
		end
		-- Kalan kunailer çevreye eşit aralıkla; odak yönünün tam tersinden başlar ki odakla üst üste binmesin.
		local ring = count - focus
		for i = 1, ring do
			throw(offset + math.pi + ((i - (ring + 1) / 2) / ring) * math.pi * 2)
		end
		return true
	end,
})
