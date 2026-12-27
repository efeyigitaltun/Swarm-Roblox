--!strict
-- Spear of Heaven: zincirli mızrak ucu oyuncunun çevresinde sürekli döner. Her tick zincirin süpürdüğü açı dilimindeki,
-- Range içindeki (Area statı büyütür) düşmanlar bir vuruş alır; yani düşman başına turda bir vuruş.
-- KillRadius varsa (evrimi Last Chance): bu silahın öldürdüğü her düşman yarıçapı büyütür (en fazla KillRadiusMax, run boyunca).
-- RadiusPulse varsa (Last Chance) yarıçap RadiusPulseTime'da bir büyüyüp küçülür: mızrak ucu spiral çizer.
-- İstemci mızrağı kendisi döndürür (ctx.DrawOrbit). Bu modülü weapon_last_chance de kullanır.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Types = require(ReplicatedStorage.Shared.Types)
local Targeting = require(ServerScriptService.Server.Core.Targeting)
local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)

local DRAW_EVERY = 0.15 -- sn; istemcideki dönüşün ayar ve açı yenileme aralığı
local TIP_RADIUS = 1 -- stud; mızrak ucunun yarı boyu (vuruş menzilinin içinde kalır)
local TURN = 2 * math.pi

type State = { Start: number, Angle: number, LastUpdate: number, NextDraw: number, Kills: number }

local states: { [any]: State } = setmetatable({}, { __mode = "k" }) :: any
local hits: { Types.Mob } = {} -- tekrar kullanılan sonuç tablosu

return WeaponBase.define({
	Id = "weapon_spear_of_heaven",
	Fire = function(weapon, ctx, level, stats)
		local origin = ctx.GetPlayerPosition(weapon.Owner)
		if origin == nil then
			return false
		end
		local now = ctx.Now()
		local state = states[weapon]
		if state == nil then
			state = { Start = now, Angle = 0, LastUpdate = now, NextDraw = now, Kills = 0 }
			states[weapon] = state
		end
		local grown = math.min(state.Kills * (level.KillRadius or 0), level.KillRadiusMax or 0)
		local pulse = if level.RadiusPulse
			then 1 + level.RadiusPulse * math.sin((now - state.Start) * TURN / (level.RadiusPulseTime or 1))
			else 1
		local radius = (level.Range + grown) * (1 + (stats.Area or 0)) * pulse
		local spin = TURN * (level.OrbitSpeed or 1) * math.max(1 + (stats.AttackSpeed or 0), 0.1) -- rad/sn
		local swept = math.min(spin * math.clamp(now - state.LastUpdate, 0, 1), TURN)
		local from = state.Angle
		state.LastUpdate = now
		state.Angle = (from + swept) % TURN

		for i = 1, Targeting.InCircle(ctx, origin, radius, hits) do
			local mob = hits[i]
			local angle = math.atan2(mob.Position.Z - origin.Z, mob.Position.X - origin.X)
			if (angle - from) % TURN < swept then
				ctx.DealDamage(mob, level.Damage, weapon.Source)
				if level.KillRadius and not mob.Alive then
					state.Kills += 1
				end
			end
		end
		if now >= state.NextDraw then
			state.NextDraw = now + DRAW_EVERY
			ctx.DrawOrbit({
				EffectId = "HeavenSpear",
				Owner = weapon.Owner,
				Radius = TIP_RADIUS,
				Angle = state.Angle,
				Spin = spin,
				Count = 1,
				OrbitRadius = radius - TIP_RADIUS,
				SecondCount = 0,
				SecondOrbitRadius = 0,
			})
		end
		return false
	end,
})
