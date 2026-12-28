--!strict
-- F2-4 Sun Axe: Cooldown dolunca oyuncunun baktığı yöne Range uzunluğunda, Width genişliğinde ateş çizgisi atar
-- (Area statı ikisini de büyütür). Çizgideki moblar anında Damage alır. Çizgi Duration sn yanar: HitInterval
-- sn'de bir içindeki moblara BurnDamage verir. Çizgide mob yoksa atmaz (bekleme başlamaz), Katana gibi.
-- Balta oyuncunun yanında belirip çizgi boyunca fırlar ("SunAxe" / "PrideAxe" mermisi, sadece görsel).
-- Delay varsa (evrimi Pride Axe): çizgi önce yere düşer, Delay sn sonra boydan boya patlar (Damage, "FireBurst"
-- efekti), yanma patlamadan sonra başlar. Bu modül weapon_pride_axe tarafından da kullanılır.
-- Yanan izler sunucuda tutulur; istemciye "FireTrail" çizgisi, yanarken üstüne "FireTongues" alevleri gider.
-- KillDamageBonus varsa (Pride Axe, Ekin): silahın öldürdüğü her mob hasarını bu kadar artırır (en fazla
-- KillDamageBonusMax); run boyunca kalır.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Types = require(ReplicatedStorage.Shared.Types)
local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)

local THROW_TIME = 0.38 -- sn; baltanın belirip çizginin sonuna uçması (sadece görsel)
local FUSE_WIDTH = 0.45 -- patlamadan önce yere düşen çizginin görsel genişliği (orana göre)
local EFFECT_EVERY = 0.25 -- iz görselinin yenilenme aralığı (sn; istemcide efekt 0.35 sn yaşar)

type Zone = {
	Start: Vector3,
	Dir: Vector3,
	Length: number,
	HalfWidth: number,
	Until: number,
	NextTick: number,
	ExplodeAt: number?, -- Delay'li atışta (Pride Axe) çizginin patlayacağı an; patlayınca nil
	Burst: boolean?, -- Delay\'li atış (Pride Axe)
}
type State = { Zones: { Zone }, NextCast: number, NextEffect: number, Kills: number }

local states: { [any]: State } = setmetatable({}, { __mode = "k" }) :: any
local found = {} -- FindMobsInRadius sonuç tablosu (tekrar kullanılır)
local inLine = {} -- çizginin içindeki moblar (tekrar kullanılır)

-- Çizginin içindeki mobları inLine'a yazar, sayısını döner.
local function collect(ctx: Types.Context, start: Vector3, dir: Vector3, length: number, halfWidth: number): number
	local center = start + dir * (length / 2)
	local radius = math.sqrt((length / 2) ^ 2 + halfWidth * halfWidth)
	local count = ctx.FindMobsInRadius(center, radius, found)
	local n = 0
	for i = 1, count do
		local mob = found[i]
		found[i] = nil :: any
		local rx, rz = mob.Position.X - start.X, mob.Position.Z - start.Z
		local along = rx * dir.X + rz * dir.Z
		if along >= 0 and along <= length and math.abs(rx * dir.Z - rz * dir.X) <= halfWidth then
			n += 1
			inLine[n] = mob
		end
	end
	return n
end

-- Vurur; öldürdüğü mob sayısını döner.
local function hit(ctx: Types.Context, mob: Types.Mob, damage: number, source: Types.DamageSource): number
	ctx.DealDamage(mob, damage, source)
	return if mob.Alive then 0 else 1
end

local function damageLine(ctx: Types.Context, zone: Zone, damage: number, source: Types.DamageSource): number
	local n = collect(ctx, zone.Start, zone.Dir, zone.Length, zone.HalfWidth)
	local kills = 0
	for i = 1, n do
		kills += hit(ctx, inLine[i], damage, source)
		inLine[i] = nil
	end
	return kills
end

local function drawLine(ctx: Types.Context, zone: Zone, effectId: string)
	ctx.SpawnEffect({
		EffectId = effectId,
		Position = zone.Start,
		Radius = zone.HalfWidth * (if zone.ExplodeAt then FUSE_WIDTH else 1),
		Direction = zone.Dir,
		Length = zone.Length,
	})
end

-- Yerdeki çizgi; yanarken (patlamayı beklemiyorsa) üstünde alevler: Pride Axe'ta patlamanın alçalan alevi.
local function drawFire(ctx: Types.Context, zone: Zone)
	drawLine(ctx, zone, "FireTrail")
	if zone.ExplodeAt == nil then
		drawLine(ctx, zone, if zone.Burst then "FireBurst" else "FireTongues")
	end
end

return WeaponBase.define({
	Id = "weapon_sun_axe",
	Fire = function(weapon, ctx, level, stats)
		local origin = ctx.GetPlayerPosition(weapon.Owner)
		if origin == nil then
			return false
		end
		local now = ctx.Now()
		local state = states[weapon]
		if state == nil then
			state = { Zones = {}, NextCast = now, NextEffect = now, Kills = 0 }
			states[weapon] = state
		end
		local zones = state.Zones
		local bonus = level.KillDamageBonus or 0
		local power = 1 + math.min(state.Kills * bonus, level.KillDamageBonusMax or 0)
		local kills = 0
		local interval = level.HitInterval or 0.5

		if now >= state.NextCast then
			local facing = ctx.GetPlayerFacing(weapon.Owner) or Vector3.zAxis
			local area = 1 + (stats.Area or 0)
			local zone: Zone = {
				Start = origin,
				Dir = facing,
				Length = level.Range * area,
				HalfWidth = (level.Width or 3) * area / 2,
				Until = 0,
				NextTick = 0,
			}
			local delay = level.Delay or 0
			local start = now + delay
			zone.Until = start + (level.Duration or 2)
			zone.NextTick = start + interval
			if delay > 0 then
				zone.ExplodeAt, zone.Burst = start, true
			end
			local n = collect(ctx, zone.Start, zone.Dir, zone.Length, zone.HalfWidth)
			if n > 0 then
				for i = 1, n do
					if zone.ExplodeAt == nil then
						kills += hit(ctx, inLine[i], level.Damage * power, weapon.Source)
					end
					inLine[i] = nil
				end
				table.insert(zones, zone)
				ctx.SpawnProjectile({
					Origin = zone.Start,
					Direction = zone.Dir,
					Speed = zone.Length / THROW_TIME,
					Range = zone.Length,
					Pierce = 1,
					Damage = 0,
					HitRadius = 0,
					VisualId = if delay > 0 then "PrideAxe" else "SunAxe",
					NoHit = true,
				}, weapon.Source)
				drawFire(ctx, zone)
				weapon:Sound(ctx, "Fire")
				if zone.ExplodeAt == nil then
					weapon:Sound(ctx, "Burn")
				end
				state.NextCast = now + level.Cooldown / math.max(1 + (stats.AttackSpeed or 0), 0.1)
			end
		end

		local drawEffect = now >= state.NextEffect
		if drawEffect then
			state.NextEffect = now + EFFECT_EVERY
		end
		local burn = level.BurnDamage or 0
		for z = #zones, 1, -1 do
			local zone = zones[z]
			local explodeAt = zone.ExplodeAt
			if explodeAt ~= nil and now >= explodeAt then
				zone.ExplodeAt = nil
				kills += damageLine(ctx, zone, level.Damage * power, weapon.Source)
				drawLine(ctx, zone, "FireBurst")
				weapon:Sound(ctx, "Burn")
			end
			while now >= zone.NextTick and zone.NextTick <= zone.Until + 1e-3 do
				zone.NextTick += interval
				if burn > 0 then
					kills += damageLine(ctx, zone, burn * power, weapon.Source)
				end
			end
			if zone.NextTick > zone.Until + 1e-3 then
				table.remove(zones, z)
			elseif drawEffect then
				drawFire(ctx, zone)
			end
		end
		if bonus > 0 then
			state.Kills += kills
		end
		return false
	end,
})
