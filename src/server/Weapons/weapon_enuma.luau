--!strict
-- Enuma: en yakın düşmana doğru hızlı saplama; oyuncudan başlayan Range x Width hattaki herkes vurulur (Area statı
-- genişliği büyütür). Ek saplamalar (ProjectileCount) sıradaki en yakın düşmanlara gider, düşman azsa atılmaz;
-- hasarları ExtraDamage oranındadır ve lazer çıkarmazlar.
-- BeamDamage varsa (evrimi Elish): her saplamada mızrağın ucundan BeamRange giden, herkesi delen bir lazer çıkar.
-- ActivateRange varsa düşman bu mesafedeyken saplama başlar (yoksa Range); kimseye yetişmeyen ek saplama atılmaz.
-- TrailDamage varsa lazerin geçtiği hat TrailDuration sn yerde kalır ve üstündekilere HitInterval'da bir hasar verir;
-- düşman kaç izin üstünde olursa olsun bir hasar alır.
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

type Trail = { From: Vector3, Direction: Vector3, Until: number }
type Trails = { List: { Trail }, NextHit: number }

local trailsOf: { [any]: Trails } = setmetatable({}, { __mode = "k" }) :: any
local burned: { [Types.Mob]: boolean } = {}
local nextCast: { [any]: number } = setmetatable({}, { __mode = "k" }) :: any
local targets: { Types.Mob } = {} -- tekrar kullanılan sonuç tabloları
local directions: { Vector3 } = {}
local hits: { Types.Mob } = {}

-- Süresi biten izleri siler, vuruş zamanı geldiyse kalanların üstündeki düşmanlara hasar verir.
local function stepTrails(weapon: any, ctx: Types.Context, level: Types.WeaponLevel, now: number)
	local trails = trailsOf[weapon]
	if trails == nil or #trails.List == 0 or now < trails.NextHit then
		return
	end
	trails.NextHit = now + (level.HitInterval or 0.3)
	table.clear(burned)
	for t = #trails.List, 1, -1 do
		local trail = trails.List[t]
		if now >= trail.Until then
			table.remove(trails.List, t)
			continue
		end
		local count =
			Targeting.InBox(ctx, trail.From, trail.Direction, level.BeamRange or 0, level.BeamWidth or 1, hits)
		for i = 1, count do
			local mob = hits[i]
			if mob.Alive and not burned[mob] then
				burned[mob] = true
				ctx.DealDamage(mob, level.TrailDamage or 0, weapon.Source)
			end
		end
	end
end

return WeaponBase.define({
	Id = "weapon_enuma",
	Fire = function(weapon, ctx, level, stats)
		local now = ctx.Now()
		stepTrails(weapon, ctx, level, now)
		local ready = nextCast[weapon] or now
		local origin = ctx.GetPlayerPosition(weapon.Owner)
		if origin == nil or now < ready then
			return false
		end
		local wanted = level.Projectiles + (stats.ProjectileCount or 0)
		local count = Targeting.Nearest(ctx, origin, level.ActivateRange or level.Range, wanted, targets)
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
		local evolved = level.BeamDamage ~= nil
		-- Oyuncunun yanındaki silah: istemci hedefe döndürür ve geri teptirir (client/Util/RecoilWeapon).
		ctx.SpawnEffect({
			EffectId = if evolved then "ElishWeapon" else "EnumaWeapon",
			Position = origin,
			Radius = 1,
			Direction = directions[1],
			Anchor = weapon.Owner,
		})
		for i = 1, count do
			local direction = directions[i]
			local extra = i > level.Projectiles
			local damage = level.Damage * (if extra then level.ExtraDamage or 1 else 1)
			local struck = Targeting.InBox(ctx, origin, direction, level.Range, width, hits)
			if extra and struck == 0 then
				continue -- lazersiz saplama kimseye yetişmiyor
			end
			for k = 1, struck do
				ctx.DealDamage(hits[k], damage, weapon.Source)
			end
			-- Elish'in ana atışında saplama çizilmez: yandaki silah lazeri kendi namlusundan atar.
			if extra or not evolved then
				ctx.SpawnProjectile({
					Origin = origin,
					Direction = direction,
					Speed = THRUST_SPEED,
					Range = level.Range,
					Pierce = 1,
					Damage = 0,
					HitRadius = 0,
					VisualId = if evolved then "ElishThrust" else "EnumaThrust",
					NoHit = true,
				}, weapon.Source)
			end
			if level.BeamDamage and not extra then
				weapon:Sound(ctx, "Beam")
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
				if level.TrailDamage and level.TrailDuration then
					local trails = trailsOf[weapon]
					if trails == nil then
						trails = { List = {}, NextHit = now }
						trailsOf[weapon] = trails
					end
					if #trails.List == 0 then
						trails.NextHit = now + (level.HitInterval or 0.3) -- lazerin kendi vuruşundan sonra başlar
					end
					local from = origin + direction * level.Range
					table.insert(trails.List, { From = from, Direction = direction, Until = now + level.TrailDuration })
					-- Görsel: istemci hattı durduğu yerde çizer; ömrü = Range / Speed.
					local length = level.BeamRange or 1
					ctx.SpawnProjectile({
						Origin = from,
						Direction = direction,
						Speed = length / level.TrailDuration,
						Range = length,
						Pierce = 1,
						Damage = 0,
						HitRadius = 0,
						VisualId = "ElishTrail",
						NoHit = true,
					}, weapon.Source)
				end
			end
		end
		weapon:Sound(ctx, "Fire")
		return false
	end,
})
