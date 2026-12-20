--!strict
-- F2-4 Sun Axe: Cooldown dolunca oyuncunun baktığı yöne Range uzunluğunda, Width genişliğinde ateş çizgisi atar
-- (Area statı ikisini de büyütür). Çizgideki moblar anında Damage alır. Çizgi Duration sn yanar: HitInterval
-- sn'de bir içindeki moblara BurnDamage verir. Çizgide mob yoksa atmaz (bekleme başlamaz), Katana gibi.
-- Delay varsa (evrimi Pride Axe): çizgi önce yere düşer, Delay sn sonra boydan boya patlar (Damage, "FireBurst"
-- efekti), yanma patlamadan sonra başlar. Bu modül weapon_pride_axe tarafından da kullanılır.
-- Yanan izler sunucuda tutulur; istemciye çizgi boyunca birkaç "FireTrail" efekti gider.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Types = require(ReplicatedStorage.Shared.Types)
local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)

local EFFECT_EVERY = 0.25 -- iz görselinin yenilenme aralığı (sn; istemcide efekt 0.35 sn yaşar)
local EFFECT_SPACING = 4 -- çizgi boyunca efekt halkaları arası (stud)

type Zone = {
	Start: Vector3,
	Dir: Vector3,
	Length: number,
	HalfWidth: number,
	Until: number,
	NextTick: number,
	ExplodeAt: number?, -- Delay'li atışta (Pride Axe) çizginin patlayacağı an; patlayınca nil
}
type State = { Zones: { Zone }, NextCast: number, NextEffect: number }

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

local function damageLine(ctx: Types.Context, zone: Zone, damage: number, source: Types.DamageSource)
	local n = collect(ctx, zone.Start, zone.Dir, zone.Length, zone.HalfWidth)
	for i = 1, n do
		ctx.DealDamage(inLine[i], damage, source)
		inLine[i] = nil
	end
end

local function drawLine(ctx: Types.Context, zone: Zone, effectId: string?)
	local segments = math.max(math.ceil(zone.Length / EFFECT_SPACING), 1)
	local step = zone.Length / segments
	local radius = math.max(zone.HalfWidth, step / 2)
	for k = 0, segments - 1 do
		ctx.SpawnEffect({
			EffectId = effectId or "FireTrail",
			Position = zone.Start + zone.Dir * ((k + 0.5) * step),
			Radius = radius,
		})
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
			state = { Zones = {}, NextCast = now, NextEffect = now }
			states[weapon] = state
		end
		local zones = state.Zones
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
				zone.ExplodeAt = start
			end
			local n = collect(ctx, zone.Start, zone.Dir, zone.Length, zone.HalfWidth)
			if n > 0 then
				for i = 1, n do
					if zone.ExplodeAt == nil then
						ctx.DealDamage(inLine[i], level.Damage, weapon.Source)
					end
					inLine[i] = nil
				end
				table.insert(zones, zone)
				drawLine(ctx, zone)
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
				damageLine(ctx, zone, level.Damage, weapon.Source)
				drawLine(ctx, zone, "FireBurst")
				weapon:Sound(ctx, "Burn")
			end
			while now >= zone.NextTick and zone.NextTick <= zone.Until + 1e-3 do
				zone.NextTick += interval
				if burn > 0 then
					damageLine(ctx, zone, burn, weapon.Source)
				end
			end
			if zone.NextTick > zone.Until + 1e-3 then
				table.remove(zones, z)
			elseif drawEffect then
				drawLine(ctx, zone)
			end
		end
		return false
	end,
})
