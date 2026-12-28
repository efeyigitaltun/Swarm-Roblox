--!strict
-- Cain & Abel: baktığı yöne Angle derecelik koninin içine seri mermi (BurstInterval arayla, sırayla sol ve sağ
-- tabancadan; koni içinde rastgele yön). Konide düşman yoksa ateş etmez.
-- VolleyInterval varsa (evrimi Sin & Virtue): o aralıkla VolleyDuration sn boyunca baraj yerine her yöne salvo.
-- Bu modülü weapon_sin_virtue de kullanır. Bekleme kendisi tutulur (Fire hep false döner).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Types = require(ReplicatedStorage.Shared.Types)
local Targeting = require(ServerScriptService.Server.Core.Targeting)
local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)

local HIT_RADIUS = 0.6
local GUN_OFFSET = 1 -- stud; iki tabancanın gövdeden yana uzaklığı (görsel)
local WAVE_EVERY = 0.1 -- sn; salvoda iki halka arası
local WAVE_TWIST = math.rad(17) -- her halka öncekine göre bu kadar döner ki mermiler aynı yoldan gitmesin

type State = {
	Shots: number, -- serideki kalan mermi
	NextShot: number,
	NextBurst: number,
	Left: boolean,
	NextVolley: number,
	VolleyWaves: number, -- salvodaki kalan halka
	NextWave: number,
	Twist: number,
}

local rng = Random.new()
local states: { [any]: State } = setmetatable({}, { __mode = "k" }) :: any
local found: { Types.Mob } = {} -- tekrar kullanılan sonuç tablosu

return WeaponBase.define({
	Id = "weapon_cain_abel",
	Fire = function(weapon, ctx, level, stats)
		local origin = ctx.GetPlayerPosition(weapon.Owner)
		if origin == nil then
			return false
		end
		local now = ctx.Now()
		local volleyEvery = level.VolleyInterval
		local state = states[weapon]
		if state == nil then
			state = {
				Shots = 0,
				NextShot = now,
				NextBurst = now,
				Left = true,
				NextVolley = 0,
				VolleyWaves = 0,
				NextWave = now,
				Twist = 0,
			}
			states[weapon] = state
		end
		local attackSpeed = math.max(1 + (stats.AttackSpeed or 0), 0.1)
		local extra = stats.ProjectileCount or 0
		-- Sol tabanca kırmızı, sağ tabanca sarı atar; evriminki daha küçük (salvoda ekranı kapatmasın).
		local function shoot(from: Vector3, angle: number, damage: number, left: boolean)
			ctx.SpawnProjectile({
				Origin = from,
				Direction = Vector3.new(math.cos(angle), 0, math.sin(angle)),
				Speed = level.ProjectileSpeed or 100,
				Range = level.Range,
				Pierce = level.Pierce or 1,
				Damage = damage,
				HitRadius = HIT_RADIUS,
				VisualId = if left
					then (if volleyEvery then "SinBullet" else "TwinBulletRed")
					else (if volleyEvery then "VirtueBullet" else "TwinBullet"),
			}, weapon.Source)
		end

		-- Salvo (evo): sürerken koni barajı durur.
		if
			volleyEvery
			and state.VolleyWaves <= 0
			and now >= state.NextVolley
			and Targeting.InCircle(ctx, origin, level.Range, found) > 0
		then
			state.NextVolley = now + volleyEvery / attackSpeed
			state.VolleyWaves = math.floor((level.VolleyDuration or 0) / WAVE_EVERY + 0.5)
			state.NextWave = now
			state.Shots = 0
			weapon:Sound(ctx, "Fire")
		end
		if state.VolleyWaves > 0 then
			while state.VolleyWaves > 0 and now >= state.NextWave do
				local count = (level.VolleyCount or 1) + extra
				for i = 1, count do
					shoot(origin, state.Twist + 2 * math.pi * i / count, level.VolleyDamage or 0, i % 2 == 1)
				end
				state.Twist += WAVE_TWIST
				state.VolleyWaves -= 1
				state.NextWave += WAVE_EVERY
			end
			state.NextBurst = now
			return false
		end

		local facing = ctx.GetPlayerFacing(weapon.Owner) or Vector3.zAxis
		local cone = level.Angle or 40
		if
			state.Shots <= 0
			and now >= state.NextBurst
			and Targeting.InArc(ctx, origin, facing, level.Range, cone, found) > 0
		then
			state.Shots = level.Projectiles + extra
			state.NextShot = now
			state.NextBurst = now + level.Cooldown / attackSpeed
			weapon:Sound(ctx, "Fire")
		end
		-- Çok mermide ya da yüksek saldırı hızında seri bekleme süresine sığacak kadar sıklaşır.
		local gap = math.min(level.BurstInterval or 0.07, level.Cooldown / attackSpeed / (level.Projectiles + extra))
		local base = math.atan2(facing.Z, facing.X)
		while state.Shots > 0 and now >= state.NextShot do
			local left = state.Left
			local side = if left then GUN_OFFSET else -GUN_OFFSET
			state.Left = not left
			local from = origin + Vector3.new(facing.Z, 0, -facing.X) * side
			shoot(from, base + math.rad(rng:NextNumber(-cone / 2, cone / 2)), level.Damage, left)
			state.Shots -= 1
			state.NextShot += gap
		end
		return false
	end,
})
