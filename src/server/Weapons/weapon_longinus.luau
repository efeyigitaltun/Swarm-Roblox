--!strict
-- Longinus: mızrak en yakın düşmana doğru Range kadar fırlar, sonra oyuncunun o anki yerine döner. Yolundaki (Width) her düşman
-- gidişte bir, dönüşte bir kez vurulur. Vuruşu bu modül hesaplar (dönüş oyuncuyu takip ettiği için); istemciye giden
-- mermi sadece görseldir (NoHit): giderken burgu döner; en uzakta ters
-- dönüp ucu önde gelir, LEG_TIME'da bir yeni yönüyle yeniden çizilir ve oyuncunun soluna, beklediği yere (HOME_SIDE) varır.
-- SlashDamage varsa (evrimi Divine Rupture): en uzak noktada ve oyuncuya ulaşınca sağa ve sola birer kesik atar.
-- Bu modülü weapon_divine_rupture de kullanır. Bekleme kendisi tutulur (Fire hep false döner).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Types = require(ReplicatedStorage.Shared.Types)
local Targeting = require(ServerScriptService.Server.Core.Targeting)
local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)

local SPREAD = math.rad(18) -- ek mızraklar arası açı (görsel düzen)
local LEG_TIME = 0.2 -- sn; dönüş görselinin yön yenileme aralığı
local LEG_EARLY = 0.02 -- sn; yuvarlama yüzünden bir tick geç kalıp görsel boşluk bırakmasın
local HOME_SIDE = 2.7 -- stud; mızrağın beklediği yer, oyuncunun solunda (client/Util/HeldSpear SIDE)
local PIERCE_ALL = 10000
-- Mızrak atılmadığı sürece oyuncunun yanında süzülür; istemciye durumu yollanır (client/Util/HeldSpear).
local HELD_GONE, HELD_IDLE, HELD_READY = 0, 1, 2
local HELD_EVERY = 0.5 -- sn; durum değişmese de yenilenir
local READY_TIME = 0.3 -- sn; atıştan bu kadar önce hedefe dönüp geri çekilir

type Spear = {
	Position: Vector3,
	Direction: Vector3,
	Left: number, -- gidişte kalan yol; 0 = dönüyor
	Hit: { [number]: boolean }, -- bu yönde vurulanların Uid'i
	Power: number, -- hasar çarpanı; ek mızrakta (ProjectileCount) ExtraDamage
	NextLeg: number,
	Shown: Vector3, -- dönüş görselinin son çizildiği yer, yönü ve anı
	ShownDirection: Vector3,
	ShownAt: number,
}
type State = { Spears: { Spear }, NextCast: number, LastUpdate: number, Held: number, NextHeld: number, Aim: Vector3 }

local states: { [any]: State } = setmetatable({}, { __mode = "k" }) :: any
local hits: { Types.Mob } = {} -- tekrar kullanılan sonuç tablosu

return WeaponBase.define({
	Id = "weapon_longinus",
	Fire = function(weapon, ctx, level, stats)
		local origin = ctx.GetPlayerPosition(weapon.Owner)
		if origin == nil then
			return false
		end
		local now = ctx.Now()
		local state = states[weapon]
		if state == nil then
			state =
				{ Spears = {}, NextCast = now, LastUpdate = now, Held = HELD_GONE, NextHeld = now, Aim = Vector3.zAxis }
			states[weapon] = state
		end
		local dt = math.clamp(now - state.LastUpdate, 0, 1)
		state.LastUpdate = now
		local area = 1 + (stats.Area or 0)
		local speed = level.ProjectileSpeed or 60
		local halfWidth = (level.Width or 4) * area / 2

		local evolved = level.SlashDamage ~= nil
		local outward = if evolved then "DivineRupture" else "Longinus"
		local returning = if evolved then "RuptureBack" else "LonginusBack"
		local turning = if evolved then "RuptureTurn" else "LonginusTurn"
		local function draw(visual: string, from: Vector3, direction: Vector3, range: number)
			ctx.SpawnProjectile({
				Origin = from,
				Direction = direction,
				Speed = speed,
				Range = math.max(range, 0.1),
				Pierce = 1,
				Damage = 0,
				HitRadius = 0,
				VisualId = visual,
				NoHit = true,
			}, weapon.Source)
		end
		local function burst(at: Vector3, direction: Vector3)
			ctx.SpawnEffect({
				EffectId = if evolved then "SpearBurstGold" else "SpearBurst",
				Position = at,
				Direction = direction,
				Radius = 1,
			})
		end
		local function slashes(from: Vector3, direction: Vector3, power: number)
			local damage = level.SlashDamage
			if damage == nil then
				return
			end
			local side = Vector3.new(direction.Z, 0, -direction.X)
			for turn = -1, 1, 2 do
				ctx.SpawnProjectile({
					Origin = from,
					Direction = side * turn,
					Speed = speed,
					Range = level.SlashRange or 0,
					Pierce = PIERCE_ALL,
					Damage = damage * power,
					HitRadius = (level.SlashWidth or 0) / 2,
					VisualId = "RuptureSlash",
				}, weapon.Source)
			end
			weapon:Sound(ctx, "Slash")
		end
		local function strike(spear: Spear, to: Vector3)
			for i = 1, Targeting.InLine(ctx, spear.Position, to, halfWidth, hits) do
				local mob = hits[i]
				if not spear.Hit[mob.Uid] then
					spear.Hit[mob.Uid] = true
					ctx.DealDamage(mob, level.Damage * spear.Power, weapon.Source)
				end
			end
			spear.Position = to
		end

		local look = ctx.GetPlayerFacing(weapon.Owner) or Vector3.zAxis
		local rest = origin + Vector3.new(look.Z, 0, -look.X) * HOME_SIDE
		local spears = state.Spears
		for s = #spears, 1, -1 do
			local spear = spears[s]
			local step = speed * dt
			if spear.Left > 0 then
				local travel = math.min(step, spear.Left)
				spear.Left -= travel
				strike(spear, spear.Position + spear.Direction * travel)
				if spear.Left <= 1e-3 then
					spear.Left = 0
					burst(spear.Position, spear.Direction)
					slashes(spear.Position, spear.Direction, spear.Power)
					table.clear(spear.Hit)
					spear.NextLeg = now
					spear.Shown, spear.ShownDirection, spear.ShownAt = spear.Position, Vector3.zero, now
				end
				continue
			end
			local home = Vector3.new(origin.X - spear.Position.X, 0, origin.Z - spear.Position.Z)
			local distance = home.Magnitude
			if distance <= step then
				strike(spear, spear.Position + home)
				burst(rest, spear.Direction)
				slashes(spear.Position, spear.Direction, spear.Power)
				state.Aim = -spear.Direction -- istemci dik duruşa bunun tersinden kalkar
				table.remove(spears, s)
				continue
			end
			spear.Direction = home / distance
			if now >= spear.NextLeg then
				spear.NextLeg = now + LEG_TIME - LEG_EARLY
				local shown = spear.Shown + spear.ShownDirection * (speed * (now - spear.ShownAt))
				local path = Vector3.new(rest.X - shown.X, 0, rest.Z - shown.Z)
				if path.Magnitude > 1 then
					local direction = path.Unit
					local first = spear.ShownDirection.Magnitude == 0
					spear.Shown, spear.ShownDirection, spear.ShownAt = shown, direction, now
					local visual = if first then turning else returning
					draw(visual, shown, direction, math.min(speed * LEG_TIME, path.Magnitude))
				end
			end
			strike(spear, spear.Position + spear.Direction * step)
		end

		if now >= state.NextCast then
			-- Menzilde kimse yoksa atmaz (bekleme başlamaz).
			local target = ctx.FindNearestMob(origin, level.Range)
			if target then
				state.NextCast = now + level.Cooldown / math.max(1 + (stats.AttackSpeed or 0), 0.1)
				local base = math.atan2(target.Position.Z - origin.Z, target.Position.X - origin.X)
				local count = level.Projectiles + (stats.ProjectileCount or 0)
				for i = 1, count do
					local angle = base + (i - (count + 1) / 2) * SPREAD
					local direction = Vector3.new(math.cos(angle), 0, math.sin(angle))
					table.insert(spears, {
						Position = origin,
						Direction = direction,
						Left = level.Range,
						Hit = {},
						Power = if i > level.Projectiles then level.ExtraDamage or 1 else 1,
						NextLeg = now,
						Shown = origin,
						ShownDirection = Vector3.zero,
						ShownAt = now,
					})
					draw(outward, origin, direction, level.Range)
				end
				weapon:Sound(ctx, "Fire")
			end
		end

		local held, aim = HELD_IDLE, state.Aim
		if #spears > 0 then
			held = HELD_GONE
		elseif state.NextCast - now <= READY_TIME and state.NextCast > now then
			local target = ctx.FindNearestMob(origin, level.Range)
			local to = if target
				then Vector3.new(target.Position.X - origin.X, 0, target.Position.Z - origin.Z)
				else Vector3.zero
			if to.Magnitude > 1e-3 then
				held, aim = HELD_READY, to.Unit
			end
		end
		if held ~= state.Held or (held ~= HELD_GONE and now >= state.NextHeld) or held == HELD_READY then
			state.Held, state.NextHeld = held, now + HELD_EVERY
			ctx.SpawnEffect({
				EffectId = if evolved then "RuptureHeld" else "LonginusHeld",
				Position = origin,
				Radius = held,
				Direction = aim,
				Anchor = weapon.Owner,
			})
		end
		return false
	end,
})
