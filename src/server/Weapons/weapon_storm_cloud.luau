--!strict
-- F1-4 evrimi Storm Cloud: Config'teki Projectiles kadar bulut çıkarır.
-- Her bulut oyuncunun çevresindeki (WanderRadius) rastgele bir düşmanı hedef seçer, CloudSpeed ile onun üstüne
-- uçar ve üstüne gelince (Range içinde) Thunderbolt'un zincirleme yıldırımını o düşmana düşürür; sonra yeni hedef
-- seçer. Her bulut en fazla StrikeInterval saniyede bir çakar. Yakında düşman yoksa oyuncunun çevresinde dolaşır.
-- Config'teki Cooldown sadece bulutların güncellenme aralığıdır; saldırı hızı StrikeInterval'ı kısaltır.
-- Bulutlar sunucuda tutulur; istemciye EFFECT_EVERY saniyede bir "StormCloud" efekti gider (kalıcı bir
-- varlık protokolü yok, bkz. PR notu).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Types = require(ReplicatedStorage.Shared.Types)
local EffectTrack = require(ServerScriptService.Server.Core.EffectTrack)
local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)
local LightningFire = require(script.Parent._LightningFire)

local EFFECT_EVERY = 0.25 -- bulut görselinin yenilenme aralığı (sn)
local EFFECT_LIFE = 0.45 -- yenilenmeyen görselin ömrü (sn)
local CLOUD_EFFECT_RADIUS = 4 -- bulut görselinin boyutu (denge değeri değil)
local ARRIVE_DISTANCE = 1
local SPACING = 6.5 -- stud; bulutlar birbirine bundan fazla yaklaşmaz (görsel: üst üste binmesinler)
local SPREAD_PASSES = 4 -- bir itme başka çifti yaklaştırabilir
local TARGET_TRIES = 4 -- başka bulutun hedefinden uzak düşman bulmak için deneme sayısı

type Cloud = {
	Position: Vector3,
	Goal: Vector3,
	Target: Types.Mob?,
	TargetUid: number,
	NextStrike: number,
	NextEffect: number, -- görselin sıradaki kaydı
	Track: number, -- görselin takip numarası
	Redirected: boolean, -- bu güncellemede hedefi değişti
}
type State = { Clouds: { Cloud }, LastUpdate: number }

local rng = Random.new()
local states: { [any]: State } = setmetatable({}, { __mode = "k" }) :: any
local found = {} -- FindMobsInRadius sonuç tablosu (tekrar kullanılır)

local function randomPointAround(center: Vector3, radius: number): Vector3
	local angle = rng:NextNumber() * 2 * math.pi
	local distance = math.sqrt(rng:NextNumber()) * radius
	return Vector3.new(center.X + math.cos(angle) * distance, center.Y, center.Z + math.sin(angle) * distance)
end

-- Hedef geçerli mi: canlı, aynı doğuş (mob tablosu havuzda yeniden kullanılır) ve oyuncunun alanında.
local function targetValid(cloud: Cloud, origin: Vector3, wander: number): boolean
	local mob = cloud.Target
	if mob == nil or not mob.Alive or mob.Uid ~= cloud.TargetUid then
		return false
	end
	local dx, dz = mob.Position.X - origin.X, mob.Position.Z - origin.Z
	return dx * dx + dz * dz <= wander * wander
end

-- Bu yer başka bir bulutun hedefine yakın mı.
local function crowded(clouds: { Cloud }, cloud: Cloud, position: Vector3): boolean
	for _, other in clouds do
		if other ~= cloud and other.Target then
			local dx, dz = other.Goal.X - position.X, other.Goal.Z - position.Z
			if dx * dx + dz * dz < SPACING * SPACING then
				return true
			end
		end
	end
	return false
end

-- Üst üste binen bulutları birbirinden iter (yatayda).
local function spread(clouds: { Cloud })
	for i = 1, #clouds do
		for j = i + 1, #clouds do
			local a, b = clouds[i], clouds[j]
			local dx, dz = b.Position.X - a.Position.X, b.Position.Z - a.Position.Z
			local distance = math.sqrt(dx * dx + dz * dz)
			if distance < SPACING then
				if distance < 1e-3 then
					dx, dz, distance = math.cos(j * 2.4), math.sin(j * 2.4), 1
				end
				local push = (SPACING - math.min(distance, SPACING)) / 2 / distance
				local offset = Vector3.new(dx * push, 0, dz * push)
				a.Position -= offset
				b.Position += offset
			end
		end
	end
end

-- Görsel hızdan yanındaki buluta doğru olan payı çıkarır (istemci iki kayıt arasında içine kaymasın).
local function avoid(clouds: { Cloud }, cloud: Cloud, velocity: Vector3): Vector3
	for _, other in clouds do
		local dx, dz = other.Position.X - cloud.Position.X, other.Position.Z - cloud.Position.Z
		local distance = math.sqrt(dx * dx + dz * dz)
		if other ~= cloud and distance > 1e-3 and distance < SPACING + 1 then
			local toward = Vector3.new(dx / distance, 0, dz / distance)
			local share = velocity.X * toward.X + velocity.Z * toward.Z
			if share > 0 then
				velocity -= toward * share
			end
		end
	end
	return velocity
end

local function pickTarget(clouds: { Cloud }, cloud: Cloud, ctx, origin: Vector3, wander: number)
	local count = ctx.FindMobsInRadius(origin, wander, found)
	if count > 0 then
		local mob = found[rng:NextInteger(1, count)]
		for _ = 1, TARGET_TRIES do
			if not crowded(clouds, cloud, mob.Position) then
				break
			end
			mob = found[rng:NextInteger(1, count)]
		end
		cloud.Target, cloud.TargetUid = mob, mob.Uid
	else
		cloud.Target, cloud.TargetUid = nil, 0
	end
	for k = 1, count do
		found[k] = nil :: any
	end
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
			state = { Clouds = {}, LastUpdate = now }
			states[weapon] = state
		end
		local dt = math.clamp(now - state.LastUpdate, 0, 1)
		state.LastUpdate = now

		-- Bulut sayısı ProjectileCount statıyla artar; yeni bulut oyuncunun yanında doğar.
		local count = level.Projectiles + (stats.ProjectileCount or 0)
		local interval = (level.StrikeInterval or 1) / math.max(1 + (stats.AttackSpeed or 0), 0.1)
		local clouds = state.Clouds
		while #clouds < count do
			table.insert(clouds, {
				Position = origin,
				Goal = randomPointAround(origin, wander),
				Target = nil,
				TargetUid = 0,
				NextStrike = now,
				NextEffect = now,
				Track = EffectTrack.Next("StormCloud"),
				Redirected = false,
			})
		end
		while #clouds > count do
			table.remove(clouds)
		end

		local radius = level.Range * (1 + (stats.Area or 0))
		local speed = level.CloudSpeed or 20
		for _, cloud in clouds do
			local previousUid = cloud.TargetUid
			local redirected = false -- hedef değişti: görselin yeni yolu beklemeden gönderilir
			if not targetValid(cloud, origin, wander) then
				pickTarget(clouds, cloud, ctx, origin, wander)
				redirected = cloud.TargetUid ~= previousUid
			end
			local target = cloud.Target
			if target then
				cloud.Goal = target.Position
			else
				-- Düşman yok: oyuncunun çevresinde dolaş.
				local fromPlayer = Vector3.new(cloud.Goal.X - origin.X, 0, cloud.Goal.Z - origin.Z)
				local toGoal = Vector3.new(cloud.Goal.X - cloud.Position.X, 0, cloud.Goal.Z - cloud.Position.Z)
				if toGoal.Magnitude <= ARRIVE_DISTANCE or fromPlayer.Magnitude > wander then
					cloud.Goal = randomPointAround(origin, wander)
					redirected = true
				end
			end

			local toGoal = Vector3.new(cloud.Goal.X - cloud.Position.X, 0, cloud.Goal.Z - cloud.Position.Z)
			local distance = toGoal.Magnitude
			if distance > 1e-3 then
				local step = math.min(speed * dt, distance)
				local moved = cloud.Position + toGoal.Unit * step
				cloud.Position = Vector3.new(moved.X, origin.Y, moved.Z)
			end
			cloud.Redirected = redirected
		end
		for _ = 1, SPREAD_PASSES do
			spread(clouds)
		end
		for _, cloud in clouds do
			local target = cloud.Target
			local redirected = cloud.Redirected
			local toGoal = Vector3.new(cloud.Goal.X - cloud.Position.X, 0, cloud.Goal.Z - cloud.Position.Z)
			local distance = toGoal.Magnitude

			-- Hedefin üstüne gelince (Range içinde) yıldırım o hedefe düşer, bulut yeni hedef seçer.
			if target and distance <= radius and now >= cloud.NextStrike then
				if LightningFire.Strike(weapon, ctx, level, cloud.Position, radius, target) then
					cloud.NextStrike = now + interval
					pickTarget(clouds, cloud, ctx, origin, wander)
					redirected = true
					if cloud.Target then
						cloud.Goal = cloud.Target.Position
					end
					toGoal = Vector3.new(cloud.Goal.X - cloud.Position.X, 0, cloud.Goal.Z - cloud.Position.Z)
					distance = toGoal.Magnitude
				end
			end
			if redirected or now >= cloud.NextEffect then
				cloud.NextEffect = now + EFFECT_EVERY
				-- Sonraki kayda kadar hedefin ötesine kaymasın.
				local velocity = if distance > 1e-3
					then toGoal.Unit * math.min(speed, distance / EFFECT_EVERY)
					else Vector3.zero
				velocity = avoid(clouds, cloud, velocity)
				ctx.SpawnEffect({
					EffectId = "StormCloud",
					Position = cloud.Position,
					Radius = CLOUD_EFFECT_RADIUS,
					Velocity = velocity,
					Duration = EFFECT_LIFE,
					Track = cloud.Track,
				})
			end
		end
		return true
	end,
})
