--!strict
-- F1-2 evrimi Ay Kesiği: oyuncu kendi etrafında döner, yarıçap içindeki her yöndeki moblara hasar.
-- Katana'nın 360° hali; yön gerekmez. Yakında mob yoksa ateşlemez (bekleme başlamaz).
-- Bosslarda menzil gövdenin kenarından ölçülür: boss, yarıçapı kadar uzakta durduğu için merkezi menzile girmez.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)

local maxBossRadius = 0
for _, boss in Config.Bosses do
	maxBossRadius = math.max(maxBossRadius, boss.HitboxRadius)
end

local hits = {} -- tekrar kullanılan sonuç tablosu

return WeaponBase.define({
	Id = "weapon_moon_slash",
	Fire = function(weapon, ctx, level, stats)
		local origin = ctx.GetPlayerPosition(weapon.Owner)
		if origin == nil then
			return false
		end
		local radius = level.Range * (1 + (stats.Area or 0))
		local count = ctx.FindMobsInRadius(origin, radius + maxBossRadius, hits)
		local n = 0
		for i = 1, count do
			local mob = hits[i]
			local boss = Config.Bosses[mob.TypeId]
			local reach = radius + (if boss then boss.HitboxRadius else 0)
			local dx, dz = mob.Position.X - origin.X, mob.Position.Z - origin.Z
			if dx * dx + dz * dz <= reach * reach then
				n += 1
				hits[n] = mob
			end
		end
		if n == 0 then
			return false
		end
		for i = 1, n do
			ctx.DealDamage(hits[i], level.Damage, weapon.Source)
		end
		ctx.SpawnEffect({ EffectId = "MoonSlash", Position = origin, Radius = radius, Anchor = weapon.Owner })
		weapon:Sound(ctx, "Fire")
		return true
	end,
})
