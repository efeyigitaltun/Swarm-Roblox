--!strict
-- Echo Arrow (Quincy Arrow evrimi): Range içindeki en yüksek canlı düşmana (boss her zaman önce) tek ok; ok sadece
-- hedefine çarpar. İsabetten Delay sn sonra aynı hedefe VolleyDamage yankı vuruşu (hedef öldüyse boşa gider).
-- Bekleme kendisi tutulur (yankılar her tick işlensin diye Fire hep false döner).
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Types = require(game:GetService("ReplicatedStorage").Shared.Types)

local SPREAD = math.rad(4) -- ek oklar arası açı (görsel düzen)
local HIT_RADIUS = 1
local found = {} -- FindMobsInRadius sonuç tablosu (tekrar kullanılır)

type Echo = { Mob: Types.Mob, Uid: number, At: number }
type State = { Echoes: { Echo }, NextCast: number, Charged: boolean }
local states: { [any]: State } = setmetatable({}, { __mode = "k" }) :: any

return WeaponBase.define({
	Id = "weapon_echo_arrow",
	Fire = function(weapon, ctx, level, stats)
		local origin = ctx.GetPlayerPosition(weapon.Owner)
		if origin == nil then
			return false
		end
		local now = ctx.Now()
		local state = states[weapon]
		if state == nil then
			state = { Echoes = {}, NextCast = now, Charged = true }
			states[weapon] = state
		end
		-- Yankılar: isabetten Delay sn sonra aynı moba (havuzdan tekrar çıkmış başka mob değilse).
		local echoes = state.Echoes
		for e = #echoes, 1, -1 do
			local echo = echoes[e]
			if now >= echo.At then
				local mob = echo.Mob
				if mob.Alive and mob.Uid == echo.Uid then
					ctx.DealDamage(mob, level.VolleyDamage or 0, weapon.Source)
					ctx.SpawnEffect({ EffectId = "ArrowEcho", Position = mob.Position, Radius = 3 })
					weapon:Sound(ctx, "Hit")
				end
				table.remove(echoes, e)
			end
		end
		-- Charge sesi atıştan ChargeLead sn önce (bekleme daha kısaysa atışın hemen ardından).
		if not state.Charged and now >= state.NextCast - Config.Sounds.ChargeLead then
			state.Charged = true
			weapon:Sound(ctx, "Charge")
		end
		if now < state.NextCast then
			return false
		end
		local count = ctx.FindMobsInRadius(origin, level.Range, found)
		local target: Types.Mob? = nil
		local bestBoss, bestHealth = false, -math.huge
		for i = 1, count do
			local mob = found[i]
			local isBoss = Config.Bosses[mob.TypeId] ~= nil
			if mob.Alive and ((isBoss and not bestBoss) or (isBoss == bestBoss and mob.Health > bestHealth)) then
				target, bestBoss, bestHealth = mob, isBoss, mob.Health
			end
			found[i] = nil :: any
		end
		if target == nil then
			return false -- hedef yok: bekleme başlamaz
		end

		local flat = Vector3.new(target.Position.X - origin.X, 0, target.Position.Z - origin.Z)
		if flat.Magnitude < 1e-3 then
			flat = Vector3.xAxis
		end
		local baseAngle = math.atan2(flat.Z, flat.X)
		local arrows = level.Projectiles + (stats.ProjectileCount or 0)
		local delay = level.Delay or 0.6
		local function onHit(mob: Types.Mob)
			table.insert(echoes, { Mob = mob, Uid = mob.Uid, At = ctx.Now() + delay })
			weapon:Sound(ctx, "Hit")
		end
		for i = 1, arrows do
			local angle = baseAngle + (i - (arrows + 1) / 2) * SPREAD
			ctx.SpawnProjectile({
				Origin = origin,
				Direction = Vector3.new(math.cos(angle), 0, math.sin(angle)),
				Speed = level.ProjectileSpeed or 140,
				Range = level.Range,
				Pierce = level.Pierce or 1,
				Damage = level.Damage, -- taban hasar; Damage statı ve krit DealDamage'de
				HitRadius = HIT_RADIUS,
				VisualId = "EchoArrow",
				OnlyTargetUid = target.Uid,
				OnHit = onHit,
			}, weapon.Source)
		end
		state.NextCast = now + level.Cooldown / math.max(1 + (stats.AttackSpeed or 0), 0.1)
		state.Charged = false
		weapon:Sound(ctx, "Fire")
		return false
	end,
})
