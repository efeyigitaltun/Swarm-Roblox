--!strict
-- Echo Arrow (Quincy Arrow evrimi): Range içindeki en yüksek canlı düşmana (boss her zaman önce) bir ok; ok sadece
-- hedefine çarpar. Ek oklar sıradaki hedeflere, tek hedef varsa hepsi ona (_ToughestShots, Ekin).
-- İsabetten Delay sn sonra okun kendi hedefine VolleyDamage yankı vuruşu (hedef öldüyse boşa gider).
-- Bekleme kendisi tutulur (yankılar her tick işlensin diye Fire hep false döner).
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)
local ArrowCharge = require(script.Parent._ArrowCharge)
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Types = require(game:GetService("ReplicatedStorage").Shared.Types)
local ToughestShots = require(script.Parent._ToughestShots)

local HIT_RADIUS = 1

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
			if now >= state.NextCast - Config.Visuals.ArrowChargeTime then
				ArrowCharge.Show(weapon, ctx, level, stats, "EchoDraw")
			end
			return false
		end
		local arrows = level.Projectiles + (stats.ProjectileCount or 0)
		local delay = level.Delay or 0.6
		local function onHit(mob: Types.Mob)
			table.insert(echoes, { Mob = mob, Uid = mob.Uid, At = ctx.Now() + delay })
			weapon:Sound(ctx, "Hit")
		end
		local fired = ToughestShots(ctx, origin, level.Range, arrows, function(from, direction, target)
			ctx.SpawnProjectile({
				Origin = from,
				Direction = direction,
				Speed = level.ProjectileSpeed or 140,
				Range = level.Range + 5, -- yandan çıkan ok da menzilin ucundaki hedefe yetişir
				Pierce = level.Pierce or 1,
				Damage = level.Damage, -- taban hasar; Damage statı ve krit DealDamage'de
				HitRadius = HIT_RADIUS,
				VisualId = "EchoArrow",
				OnlyTargetUid = target.Uid,
				OnHit = onHit,
			}, weapon.Source)
		end)
		if not fired then
			return false -- hedef yok: bekleme başlamaz
		end
		state.NextCast = now + level.Cooldown / math.max(1 + (stats.AttackSpeed or 0), 0.1)
		state.Charged = false
		ArrowCharge.Fired(weapon, ctx, origin, "EchoDraw")
		weapon:Sound(ctx, "Fire")
		return false
	end,
})
