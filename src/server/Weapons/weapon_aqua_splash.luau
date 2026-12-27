--!strict
-- F2-4 Aqua Splash: Cooldown dolunca, Range içinde düşman varsa en yakın düşmana doğru dalga çıkar.
-- Dalga yerde ProjectileSpeed ile Range kadar ilerler; ön cephesi Width genişliğindedir (Area statı büyütür).
-- Cepheye değen her mob bu dalgadan bir kez Damage alır ve dalga yönünde Knockback kadar itilir.
-- Projectiles + ProjectileCount kadar dalga eşit açılarla çıkar (2 = ileri + geri).
-- Bu modül evrimi weapon_tsunami tarafından da kullanılır (tek, çok geniş dalga).
-- Dalgalar çıktıkları yerden ilerler, oyuncuyu takip etmez. Sunucuda tutulur, istemciye "AquaWave" (evrimde "TsunamiWave") efekti gider.
local ServerScriptService = game:GetService("ServerScriptService")

local EffectTrack = require(ServerScriptService.Server.Core.EffectTrack)
local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)

local EFFECT_EVERY = 0.1 -- dalga görselinin yenilenme aralığı (sn)
local FRONT_SLACK = 1 -- cephenin ileri-geri kalınlık payı (stud); hızlı tick'te mob atlanmasın

type Wave = { Origin: Vector3, Dir: Vector3, Traveled: number, Hit: { [number]: boolean }, Track: number }
type State = { Waves: { Wave }, NextCast: number, LastUpdate: number, NextEffect: number }

local states: { [any]: State } = setmetatable({}, { __mode = "k" }) :: any
local found = {} -- FindMobsInRadius sonuç tablosu (tekrar kullanılır)

local function flatUnit(v: Vector3, fallback: Vector3): Vector3
	local flat = Vector3.new(v.X, 0, v.Z)
	if flat.Magnitude < 1e-3 then
		return fallback
	end
	return flat.Unit
end

return WeaponBase.define({
	Id = "weapon_aqua_splash",
	Fire = function(weapon, ctx, level, stats)
		local origin = ctx.GetPlayerPosition(weapon.Owner)
		if origin == nil then
			return false
		end
		local now = ctx.Now()
		local state = states[weapon]
		if state == nil then
			state = { Waves = {}, NextCast = now, LastUpdate = now, NextEffect = now }
			states[weapon] = state
		end
		local dt = math.clamp(now - state.LastUpdate, 0, 1)
		state.LastUpdate = now
		local travel = level.Range
		local effectId = if weapon.Id == "weapon_tsunami" then "TsunamiWave" else "AquaWave"

		-- Yeni dalga: menzilde düşman yoksa beklemez, düşman gelince hemen çıkar.
		if now >= state.NextCast then
			local target = ctx.FindNearestMob(origin, travel)
			if target then
				local facing = ctx.GetPlayerFacing(weapon.Owner) or Vector3.zAxis
				local dir = flatUnit(target.Position - origin, facing)
				local count = level.Projectiles + (stats.ProjectileCount or 0)
				for i = 0, count - 1 do
					local angle = 2 * math.pi * i / count
					local c, s = math.cos(angle), math.sin(angle)
					local rotated = Vector3.new(dir.X * c - dir.Z * s, 0, dir.X * s + dir.Z * c)
					table.insert(state.Waves, {
						Origin = origin,
						Dir = rotated,
						Traveled = 0,
						Hit = {},
						Track = EffectTrack.Next(effectId),
					})
				end
				weapon:Sound(ctx, "Fire")
				state.NextCast = now + level.Cooldown / math.max(1 + (stats.AttackSpeed or 0), 0.1)
			end
		end

		local waves = state.Waves
		if #waves == 0 then
			return false
		end
		local halfWidth = (level.Width or 8) * (1 + (stats.Area or 0)) / 2
		local speed = level.ProjectileSpeed or 30
		local knockback = level.Knockback or 0
		local drawEffect = now >= state.NextEffect
		if drawEffect then
			state.NextEffect = now + EFFECT_EVERY
		end
		for w = #waves, 1, -1 do
			local wave = waves[w]
			local from = wave.Traveled
			local to = math.min(from + speed * dt, travel)
			local dir = wave.Dir
			local center = wave.Origin + dir * ((from + to) / 2)
			local halfDepth = (to - from) / 2 + FRONT_SLACK
			local count = ctx.FindMobsInRadius(center, math.sqrt(halfWidth * halfWidth + halfDepth * halfDepth), found)
			for i = 1, count do
				local mob = found[i]
				found[i] = nil :: any
				if not wave.Hit[mob.Uid] then
					local rx, rz = mob.Position.X - wave.Origin.X, mob.Position.Z - wave.Origin.Z
					local along = rx * dir.X + rz * dir.Z
					local side = math.abs(rx * dir.Z - rz * dir.X)
					if along >= from - FRONT_SLACK and along <= to + FRONT_SLACK and side <= halfWidth then
						wave.Hit[mob.Uid] = true
						ctx.DealDamage(mob, level.Damage, weapon.Source)
						if knockback > 0 then
							ctx.PushMob(mob, dir * knockback)
						end
					end
				end
			end
			wave.Traveled = to
			if drawEffect then
				ctx.SpawnEffect({
					EffectId = effectId,
					Position = wave.Origin + dir * to,
					Radius = halfWidth,
					Direction = dir,
					Track = wave.Track,
				})
			end
			if to >= travel then
				table.remove(waves, w)
			end
		end
		return false
	end,
})
