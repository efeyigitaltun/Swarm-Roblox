--!strict
-- Thunderbolt ve evrimi Storm Cloud'un ortak yıldırımı ("_" ile başladığı için Content bunu silah saymaz).
-- Oyuncunun çevresinde (Range) rastgele bir moba yıldırım düşer, sonra her atlamada ChainRange içindeki
-- en yakın vurulmamış moba zincirlenir (en fazla Chains atlama). Her atlamada hasar
-- seken silahların ortak kuralıyla: 1. atlama %70, sonrakiler %50 (StatRules.Bounce*). Aynı yıldırım bir mobu
-- iki kez vurmaz.
-- Mermi yok, vuruş anlıktır; istemciye ilk vuruş için "Lightning", her atlama için "LightningArc" çizgisi gider.
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Types = require(game:GetService("ReplicatedStorage").Shared.Types)

local STRIKE_EFFECT_RADIUS = 4 -- görsel: yerdeki halkanın boyu; istemci bu boyda çift çakma, halka ve kıvılcım çizer
local ARC_EFFECT_WIDTH = 1 -- zincir çizgisinin görsel kalınlığı

local rng = Random.new()
local found = {} -- FindMobsInRadius sonuç tablosu (tekrar kullanılır)
local hitUids = {} -- bu yıldırımın vurduğu mob Uid'leri (tekrar kullanılır)

-- first verilirse (canlıysa) yıldırım önce ona düşer; yoksa origin çevresindeki radius içinde rastgele moba.
local function strike(
	weapon: WeaponBase.Weapon,
	ctx,
	level,
	origin: Vector3,
	radius: number,
	first: Types.Mob?
): boolean
	local mob: Types.Mob
	if first and first.Alive then
		mob = first
	else
		local count = ctx.FindMobsInRadius(origin, radius, found)
		if count == 0 then
			return false
		end
		mob = found[rng:NextInteger(1, count)]
		for k = 1, count do
			found[k] = nil :: any
		end
	end

	weapon:Sound(ctx, "Fire")
	table.clear(hitUids)
	local damage = level.Damage -- taban hasar; Damage statı ve krit DealDamage'de
	local chainRange = level.ChainRange or 10
	local baseDamage = damage
	local chainIndex = 0
	local rules = Config.StatRules
	local jumps = level.Chains or 0
	local from: Vector3? = nil -- önceki vuruşun yeri (zincir çizgisi buradan başlar)
	while true do
		-- Mob ölünce havuza döner; konumu hasardan önce alınır.
		local position = mob.Position
		hitUids[mob.Uid] = true
		local jump = if from then Vector3.new(position.X - from.X, 0, position.Z - from.Z) else Vector3.zero
		if from == nil then
			ctx.SpawnEffect({ EffectId = "Lightning", Position = position, Radius = STRIKE_EFFECT_RADIUS })
		elseif jump.Magnitude > 0.1 then
			ctx.SpawnEffect({
				EffectId = "LightningArc",
				Position = from,
				Radius = ARC_EFFECT_WIDTH,
				Direction = jump.Unit,
				Length = jump.Magnitude,
			})
		end
		from = position
		ctx.DealDamage(mob, damage, weapon.Source)
		if jumps <= 0 then
			break
		end

		local n = ctx.FindMobsInRadius(position, chainRange, found)
		local best, bestD = nil, math.huge
		for k = 1, n do
			local candidate = found[k]
			if candidate.Alive and not hitUids[candidate.Uid] then
				local dx, dz = candidate.Position.X - position.X, candidate.Position.Z - position.Z
				local d = dx * dx + dz * dz
				if d < bestD then
					best, bestD = candidate, d
				end
			end
			found[k] = nil :: any
		end
		if best == nil then
			break
		end
		mob = best
		jumps -= 1
		chainIndex += 1
		damage = baseDamage * (if chainIndex == 1 then rules.BounceFirstMultiplier else rules.BounceRestMultiplier)
	end
	return true
end

-- Storm Cloud bulutları da aynı yıldırımı kullanır: origin etrafındaki radius içinde rastgele moba düşer.
local LightningFire = {}
LightningFire.Strike = strike

function LightningFire.Fire(weapon: WeaponBase.Weapon, ctx, level, stats): boolean
	local origin = ctx.GetPlayerPosition(weapon.Owner)
	if origin == nil then
		return false
	end
	local radius = level.Range * (1 + (stats.Area or 0))
	local strikes = level.Projectiles + (stats.ProjectileCount or 0)
	local fired = false
	for _ = 1, strikes do
		if strike(weapon, ctx, level, origin, radius) then
			fired = true
		end
	end
	return fired
end

return LightningFire
