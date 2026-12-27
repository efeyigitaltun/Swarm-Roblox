--!strict
-- Enuma: en yakın düşmana doğru hızlı saplama; oyuncudan başlayan Range x Width hattaki herkes vurulur (Area statı
-- genişliği büyütür). Ek saplamalar (ProjectileCount) sıradaki en yakın düşmanlara gider, düşman azsa atılmaz;
-- hasarları ExtraDamage oranındadır ve lazer çıkarmazlar.
-- BeamDamage varsa (evrimi Elish): her saplamada mızrağın ucundan BeamRange giden, herkesi delen bir lazer çıkar.
-- Bu modülü weapon_elish de kullanır. Bekleme kendisi tutulur: tick'ten (1/15 sn) kalan pay sıradaki saplamaya sayılır,
-- yoksa bu kadar hızlı silahta bekleme yukarı yuvarlanır (0.36 yerine 0.4).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Types = require(ReplicatedStorage.Shared.Types)
local Targeting = require(ServerScriptService.Server.Core.Targeting)
local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)

local THRUST_SPEED = 110 -- stud/sn; saplama görselinin hızı
local BEAM_SPEED = 300 -- stud/sn; lazerin ilerleyişi
local CARRY = 0.1 -- sn; en fazla bu kadar gecikme sıradaki saplamaya sayılır
local PIERCE_ALL = 10000

local nextCast: { [any]: number } = setmetatable({}, { __mode = "k" }) :: any
local targets: { Types.Mob } = {} -- tekrar kullanılan sonuç tabloları
local directions: { Vector3 } = {}
local hits: { Types.Mob } = {}

return WeaponBase.define({
	Id = "weapon_enuma",
	Fire = function(weapon, ctx, level, stats)
		local now = ctx.Now()
		local ready = nextCast[weapon] or now
		local origin = ctx.GetPlayerPosition(weapon.Owner)
		if origin == nil or now < ready then
			return false
		end
		local wanted = level.Projectiles + (stats.ProjectileCount or 0)
		local count = Targeting.Nearest(ctx, origin, level.Range, wanted, targets)
		if count == 0 then
			return false
		end
		nextCast[weapon] = math.max(ready, now - CARRY) + level.Cooldown / math.max(1 + (stats.AttackSpeed or 0), 0.1)
		-- Yönler vuruştan önce alınır: ilk saplama sıradaki hedefi öldürebilir.
		for i = 1, count do
			local flat = Vector3.new(targets[i].Position.X - origin.X, 0, targets[i].Position.Z - origin.Z)
			directions[i] = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.zAxis
		end
		local width = (level.Width or 3) * (1 + (stats.Area or 0))
		for i = 1, count do
			local direction = directions[i]
			local extra = i > level.Projectiles
			local damage = level.Damage * (if extra then level.ExtraDamage or 1 else 1)
			for k = 1, Targeting.InBox(ctx, origin, direction, level.Range, width, hits) do
				ctx.DealDamage(hits[k], damage, weapon.Source)
			end
			ctx.SpawnProjectile({
				Origin = origin,
				Direction = direction,
				Speed = THRUST_SPEED,
				Range = level.Range,
				Pierce = 1,
				Damage = 0,
				HitRadius = 0,
				VisualId = "EnumaThrust",
				NoHit = true,
			}, weapon.Source)
			if level.BeamDamage and not extra then
				ctx.SpawnProjectile({
					Origin = origin + direction * level.Range,
					Direction = direction,
					Speed = BEAM_SPEED,
					Range = level.BeamRange or 0,
					Pierce = PIERCE_ALL,
					Damage = level.BeamDamage,
					HitRadius = (level.BeamWidth or 1) / 2,
					VisualId = "ElishBeam",
				}, weapon.Source)
			end
		end
		weapon:Sound(ctx, "Fire")
		return false
	end,
})
