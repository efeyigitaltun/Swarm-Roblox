--!strict
-- Spear of Heaven: zincirli mızrak ucu oyuncunun çevresinde sürekli döner. Her tick zincirin süpürdüğü açı dilimindeki,
-- Range içindeki (Area statı büyütür) düşmanlar bir vuruş alır; yani düşman başına turda bir vuruş.
-- Oyuncu ya da düşman yürüyünce düşmanın açısı iki tick arasında zincirin arkasına kayabilir: süpürme bu kaymayla
-- birlikte ölçülür, yine de kaçan düşman LATE_TURN tur vurulmadan kalamaz.
-- Oyuncu zinciri kendi ekranındaki yerinde görür, sunucudaki konumu ise ağ gecikmesi kadar geridedir: yürürken vuruş
-- alanı gidilen yöne LEAD_TIME sn'lik yol kadar kayar (büyümez). Duran oyuncuda yeri aynıdır.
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
local MIN_TURN = 0.5 -- tur; zincirin arkasına kayan düşmana son vuruştan sonra en az bu kadar geçince vurulur (üst üste vurulmasın)
local LATE_TURN = 1.1 -- tur; menzilde bu kadar vurulmadan kalan düşman vurulur

local LEAD_TIME = 0.15 -- sn
local LEAD_MAX = 5 -- stud; atılma ve ışınlanmada alan daha fazla kaymaz
local LEAD_SMOOTH = 0.5 -- her güncellemede hızın yeni ölçüme yaklaşma payı

type State = {
	Position: Vector3,
	Velocity: Vector3,
	Start: number,
	Angle: number,
	LastUpdate: number,
	NextDraw: number,
	Kills: number,
	-- Menzildeki düşmanlar (Uid -> son açı / son vuruş ya da menzile giriş anı); her tick eskisiyle yer değiştirir.
	Angles: { [number]: number },
	LastAngles: { [number]: number },
	Since: { [number]: number },
	LastSince: { [number]: number },
}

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
			state = {
				Position = origin,
				Velocity = Vector3.zero,
				Start = now,
				Angle = 0,
				LastUpdate = now,
				NextDraw = now,
				Kills = 0,
				Angles = {},
				LastAngles = {},
				Since = {},
				LastSince = {},
			}
			states[weapon] = state
		end
		local grown = math.min(state.Kills * (level.KillRadius or 0), level.KillRadiusMax or 0)
		local pulse = if level.RadiusPulse
			then 1 + level.RadiusPulse * math.sin((now - state.Start) * TURN / (level.RadiusPulseTime or 1))
			else 1
		local radius = (level.Range + grown) * (1 + (stats.Area or 0)) * pulse
		local spin = TURN * (level.OrbitSpeed or 1) * math.max(1 + (stats.AttackSpeed or 0), 0.1) -- rad/sn
		local elapsed = math.clamp(now - state.LastUpdate, 0, 1)
		local swept = math.min(spin * elapsed, TURN)
		local from = state.Angle
		if elapsed > 0 then
			local step = Vector3.new(origin.X - state.Position.X, 0, origin.Z - state.Position.Z)
			state.Velocity += (step / elapsed - state.Velocity) * LEAD_SMOOTH
			state.Position = origin
		end
		local lead = state.Velocity * LEAD_TIME
		if lead.Magnitude > LEAD_MAX then
			lead = lead.Unit * LEAD_MAX
		end
		local seen = origin + lead -- oyuncunun ekrandaki yeri
		state.LastUpdate = now
		state.Angle = (from + swept) % TURN

		state.Angles, state.LastAngles = state.LastAngles, state.Angles
		state.Since, state.LastSince = state.LastSince, state.Since
		table.clear(state.Angles)
		table.clear(state.Since)
		local turnTime = TURN / spin
		for i = 1, Targeting.InCircle(ctx, seen, radius, hits) do
			local mob = hits[i]
			local uid = mob.Uid
			local angle = math.atan2(mob.Position.Z - seen.Z, mob.Position.X - seen.X)
			local last, since = state.LastAngles[uid], state.LastSince[uid] or now
			local swiped = (angle - from) % TURN < swept
			if not swiped and last then
				local drift = (angle - last + math.pi) % TURN - math.pi
				local passed = (last - from) % TURN + drift < swept -- zincirin önündeydi, arkasına kaydı
				swiped = now - since >= turnTime * (if passed then MIN_TURN else LATE_TURN)
			end
			state.Angles[uid] = angle
			state.Since[uid] = if swiped then now else since
			if swiped then
				ctx.DealDamage(mob, level.Damage, weapon.Source)
<<<<<<< HEAD
				weapon:Sound(ctx, "Fire") -- zincir; sıklığı WeaponSoundGaps belirler
				weapon:Sound(ctx, "Hit") -- mızrak ucunun kesişi
=======
				weapon:Sound(ctx, "Fire") -- sıklığı WeaponSoundGaps belirler
>>>>>>> origin/main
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
