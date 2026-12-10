--!strict
-- Shuriken ve Shuriken Barrage'ın ortak atışı ("_" ile başladığı için Content bunu silah saymaz).
-- En yakın moba doğru yelpaze şeklinde shuriken atar. Sekme, süre ve "aynı mobu iki kez vurmama"
-- ProjectileSystem'de yapılır; sayılar Config'teki seviye satırından gelir.
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)

local SPREAD = math.rad(10) -- iki shuriken arasındaki açı (görsel düzen, denge değeri değil)
local HIT_RADIUS = 1

-- Süreli atışlarda (Duration, ör. Shuriken Barrage) önceki shuriken bitmeden yenisi atılmaz:
-- silah başına "meşgul bitiş zamanı". Saldırı hızı statı bu kuralı delemez.
local busyUntil: { [any]: number } = setmetatable({}, { __mode = "k" }) :: any

local function fire(weapon: WeaponBase.Weapon, ctx, level, stats): boolean
	if level.Duration and ctx.Now() < (busyUntil[weapon] or 0) then
		return false
	end
	local origin = ctx.GetPlayerPosition(weapon.Owner)
	if origin == nil then
		return false
	end
	local target = ctx.FindNearestMob(origin, level.Range)
	if target == nil then
		return false
	end

	local flat = Vector3.new(target.Position.X - origin.X, 0, target.Position.Z - origin.Z)
	if flat.Magnitude < 1e-3 then
		flat = Vector3.xAxis
	end
	local baseAngle = math.atan2(flat.Z, flat.X)
	local count = level.Projectiles + (stats.ProjectileCount or 0)
	-- Bounces = -1: süre (Duration) dolana kadar sınırsız sekme.
	local bounces = level.Bounces or 0
	if bounces < 0 then
		bounces = math.huge
	end

	for i = 1, count do
		local angle = baseAngle + (i - (count + 1) / 2) * SPREAD
		ctx.SpawnProjectile({
			Origin = origin,
			Direction = Vector3.new(math.cos(angle), 0, math.sin(angle)),
			Speed = level.ProjectileSpeed or 70,
			Range = level.Range,
			Pierce = level.Pierce or 1,
			Damage = level.Damage, -- taban hasar; Damage statı ve krit vuruşta DealDamage'de
			HitRadius = HIT_RADIUS,
			VisualId = "Shuriken",
			Bounces = bounces,
			BounceRange = level.BounceRange or level.Range,
			BounceDamageMultiplier = level.BounceDamageMultiplier,
			Lifetime = level.Duration,
		}, weapon.Source)
	end
	if level.Duration then
		busyUntil[weapon] = ctx.Now() + level.Duration
	end
	return true
end

return fire
