--!strict
-- F4-4 Ice Walker: Cooldown sn'de bir basılan yere buz parçası düşer (Area yarıçap, Area statı büyütür; Duration sn
-- kalır). Oyuncu son parçadan MOVE_MIN stud uzaklaşmadıysa (duruyorsa) yeni parça yerine o parçanın süresi yenilenir.
-- Parçanın üstündeki mob HitInterval sn'de bir Damage alır ve yavaşlar; aynı mob kaç parçaya değerse değsin
-- HitInterval'da bir vurulur (saldırı hızı statı
-- bu aralığı ve parça sıklığını kısaltır).
-- VolleyInterval varsa (evrimi Ice Age) ayrıca baktığı yöne yelpaze şeklinde buz sarkıtları fırlatır.
-- Bu modül weapon_ice_age tarafından da kullanılır. İstemciye "IceTrail" efekti ve "Icicle" mermisi gider.
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)
local MobHitTimer = require(script.Parent._MobHitTimer)

local MOVE_MIN = 1 -- yeni parça için oyuncunun son parçadan uzaklaşması gereken mesafe (stud)
local EFFECT_EVERY = 0.3 -- parça görselinin yenilenme aralığı (sn; istemcide efekt 0.35 sn yaşar)
local HIT_RADIUS = 1 -- sarkıt merminin yarıçapı

type Patch = { Position: Vector3, Until: number }
type State = {
	Patches: { Patch },
	NextDrop: number,
	LastDrop: Patch?,
	NextVolley: number,
	NextEffect: number,
	Hits: MobHitTimer.Timer,
}

local states: { [any]: State } = setmetatable({}, { __mode = "k" }) :: any
local found = {} -- FindMobsInRadius sonuç tablosu (tekrar kullanılır)

return WeaponBase.define({
	Id = "weapon_ice_walker",
	Fire = function(weapon, ctx, level, stats)
		local origin = ctx.GetPlayerPosition(weapon.Owner)
		if origin == nil then
			return false
		end
		local now = ctx.Now()
		local state = states[weapon]
		if state == nil then
			state = {
				Patches = {},
				NextDrop = now,
				LastDrop = nil,
				NextVolley = now,
				NextEffect = now,
				Hits = MobHitTimer.new(),
			}
			states[weapon] = state
		end
		local attackSpeed = math.max(1 + (stats.AttackSpeed or 0), 0.1)
		local patches = state.Patches

		if now >= state.NextDrop then
			local last = state.LastDrop
			local untilTime = now + (level.Duration or 2)
			local dx, dz =
				if last then origin.X - last.Position.X else 0, if last then origin.Z - last.Position.Z else 0
			if last and now < last.Until and dx * dx + dz * dz < MOVE_MIN * MOVE_MIN then
				last.Until = untilTime
			else
				local patch = { Position = origin, Until = untilTime }
				table.insert(patches, patch)
				state.LastDrop = patch
				weapon:Sound(ctx, "Fire")
			end
			state.NextDrop = now + level.Cooldown / attackSpeed
		end

		local radius = (level.Area or 2.5) * (1 + (stats.Area or 0))
		local interval = (level.HitInterval or 0.5) / attackSpeed
		local slowFactor = 1 - (level.Slow or 0)
		local slowDuration = level.SlowDuration or 1
		local drawEffect = now >= state.NextEffect
		if drawEffect then
			state.NextEffect = now + EFFECT_EVERY
		end
		for p = #patches, 1, -1 do
			local patch = patches[p]
			if now >= patch.Until then
				table.remove(patches, p)
				continue
			end
			local count = ctx.FindMobsInRadius(patch.Position, radius, found)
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
				ctx.SpawnEffect({ EffectId = "IceTrail", Position = patch.Position, Radius = radius })
			end
		end
		MobHitTimer.Prune(state.Hits, now)

		-- Ice Age: baktığı yöne yelpaze şeklinde buz sarkıtları (menzilde düşman varsa).
		local volleyInterval = level.VolleyInterval
		if volleyInterval and now >= state.NextVolley and ctx.FindNearestMob(origin, level.Range) then
			local facing = ctx.GetPlayerFacing(weapon.Owner) or Vector3.zAxis
			local baseAngle = math.atan2(facing.Z, facing.X)
			local spread = math.rad(level.Spread or 15)
			local count = level.Projectiles + (stats.ProjectileCount or 0)
			for i = 1, count do
				local angle = baseAngle + (i - (count + 1) / 2) * spread
				ctx.SpawnProjectile({
					Origin = origin,
					Direction = Vector3.new(math.cos(angle), 0, math.sin(angle)),
					Speed = level.ProjectileSpeed or 60,
					Range = level.Range,
					Pierce = level.Pierce or 1,
					Damage = level.VolleyDamage or level.Damage,
					HitRadius = HIT_RADIUS,
					VisualId = "Icicle",
				}, weapon.Source)
			end
			weapon:Sound(ctx, "Icicle")
			state.NextVolley = now + volleyInterval / attackSpeed
		end
		return false
	end,
})
