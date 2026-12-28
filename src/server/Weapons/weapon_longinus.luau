--!strict
-- Longinus: mızrak en yakın düşmana doğru Range kadar fırlar, sonra oyuncunun o anki yerine döner. Yolundaki (Width) her düşman
-- gidişte bir, dönüşte bir kez vurulur. Vuruşu bu modül hesaplar (dönüş oyuncuyu takip ettiği için); istemciye giden
-- mermi sadece görseldir (NoHit): giderken burgu, dönerken çark gibi döner ve dönüşte LEG_TIME'da bir yeni yönüyle yeniden çizilir.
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
local PIERCE_ALL = 10000

type Spear = {
	Position: Vector3,
	Direction: Vector3,
	Left: number, -- gidişte kalan yol; 0 = dönüyor
	Hit: { [number]: boolean }, -- bu yönde vurulanların Uid'i
	Power: number, -- hasar çarpanı; ek mızrakta (ProjectileCount) ExtraDamage
	NextLeg: number,
}
type State = { Spears: { Spear }, NextCast: number, LastUpdate: number }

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
			state = { Spears = {}, NextCast = now, LastUpdate = now }
			states[weapon] = state
		end
		local dt = math.clamp(now - state.LastUpdate, 0, 1)
		state.LastUpdate = now
		local area = 1 + (stats.Area or 0)
		local speed = level.ProjectileSpeed or 60
		local halfWidth = (level.Width or 4) * area / 2

		local evolved = level.SlashDamage ~= nil
		local outward = if evolved then "DivineRupture" else "Longinus"
		local returning = if evolved then "RuptureSpin" else "LonginusSpin"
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
				end
				continue
			end
			local home = Vector3.new(origin.X - spear.Position.X, 0, origin.Z - spear.Position.Z)
			local distance = home.Magnitude
			if distance <= step then
				strike(spear, spear.Position + home)
				burst(spear.Position, spear.Direction)
				slashes(spear.Position, spear.Direction, spear.Power)
				table.remove(spears, s)
				continue
			end
			spear.Direction = home / distance
			if now >= spear.NextLeg then
				spear.NextLeg = now + LEG_TIME - LEG_EARLY
				draw(returning, spear.Position, spear.Direction, math.min(speed * LEG_TIME, distance))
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
					})
					draw(outward, origin, direction, level.Range)
				end
				weapon:Sound(ctx, "Fire")
			end
		end
		return false
	end,
})
