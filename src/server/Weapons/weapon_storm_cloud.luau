--!strict
-- F1-4 evrimi Storm Cloud: seviye kadar bulut çıkarır (L1: 1 ... L5: 5; Projectiles = bulut sayısı).
-- Bulutlar oyuncunun çevresinde (WanderRadius) rastgele noktalara doğru dolaşır; her bulut StrikeInterval
-- saniyede bir, altındaki (Range) rastgele bir düşmana Thunderbolt'un zincirleme yıldırımını düşürür.
-- Config'teki Cooldown sadece bulutların güncellenme aralığıdır; saldırı hızı StrikeInterval'ı kısaltır.
-- Bulutlar sunucuda tutulur; istemciye EFFECT_EVERY saniyede bir "StormCloud" efekti gider (kalıcı bir
-- varlık protokolü yok, bkz. PR notu).
local ServerScriptService = game:GetService("ServerScriptService")

local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)
local LightningFire = require(script.Parent._LightningFire)

local EFFECT_EVERY = 0.5 -- bulut görselinin yenilenme aralığı (sn, görsel ayar)
local ARRIVE_DISTANCE = 1

type Cloud = { Position: Vector3, Goal: Vector3, NextStrike: number }
type State = { Clouds: { Cloud }, LastUpdate: number, NextEffect: number }

local rng = Random.new()
local states: { [any]: State } = setmetatable({}, { __mode = "k" }) :: any

local function randomPointAround(center: Vector3, radius: number): Vector3
	local angle = rng:NextNumber() * 2 * math.pi
	local distance = math.sqrt(rng:NextNumber()) * radius
	return Vector3.new(center.X + math.cos(angle) * distance, center.Y, center.Z + math.sin(angle) * distance)
end

return WeaponBase.define({
	Id = "weapon_storm_cloud",
	Fire = function(weapon, ctx, level, stats)
		local origin = ctx.GetPlayerPosition(weapon.Owner)
		if origin == nil then
			return false
		end
		local now = ctx.Now()
		local wander = level.WanderRadius or 25
		local state = states[weapon]
		if state == nil then
			state = { Clouds = {}, LastUpdate = now, NextEffect = now }
			states[weapon] = state
		end
		local dt = math.clamp(now - state.LastUpdate, 0, 1)
		state.LastUpdate = now

		-- Bulut sayısı seviyeyle (ve ProjectileCount statıyla) artar; yeni bulut oyuncunun yanında doğar.
		local count = level.Projectiles + (stats.ProjectileCount or 0)
		local interval = (level.StrikeInterval or 1) / math.max(1 + (stats.AttackSpeed or 0), 0.1)
		local clouds = state.Clouds
		while #clouds < count do
			table.insert(clouds, {
				Position = origin,
				Goal = randomPointAround(origin, wander),
				-- Bulutlar aynı anda çakmasın diye ilk yıldırımlar aralığa yayılır.
				NextStrike = now + interval * (#clouds / count),
			})
		end
		while #clouds > count do
			table.remove(clouds)
		end

		local radius = level.Range * (1 + (stats.Area or 0))
		local speed = level.CloudSpeed or 8
		local drawEffect = now >= state.NextEffect
		if drawEffect then
			state.NextEffect = now + EFFECT_EVERY
		end
		for _, cloud in clouds do
			-- Oyuncu uzaklaştıysa (alanın dışına çıktıysa) bulut yeni hedefi oyuncunun çevresinde seçer.
			local toGoal = Vector3.new(cloud.Goal.X - cloud.Position.X, 0, cloud.Goal.Z - cloud.Position.Z)
			local fromPlayer = Vector3.new(cloud.Goal.X - origin.X, 0, cloud.Goal.Z - origin.Z)
			if toGoal.Magnitude <= ARRIVE_DISTANCE or fromPlayer.Magnitude > wander then
				cloud.Goal = randomPointAround(origin, wander)
			else
				local step = math.min(speed * dt, toGoal.Magnitude)
				local moved = cloud.Position + toGoal.Unit * step
				cloud.Position = Vector3.new(moved.X, origin.Y, moved.Z)
			end
			if now >= cloud.NextStrike then
				-- Altında düşman yoksa beklemez, bir sonraki güncellemede tekrar dener.
				if LightningFire.Strike(weapon, ctx, level, cloud.Position, radius) then
					cloud.NextStrike = now + interval
				end
			end
			if drawEffect then
				ctx.SpawnEffect({ EffectId = "StormCloud", Position = cloud.Position, Radius = radius })
			end
		end
		return true
	end,
})
