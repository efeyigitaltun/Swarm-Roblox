--!strict
-- Sunucu tarafı mermiler: düz tablo, havuzdan, Instance yok. XZ düzleminde düz çizgide uçar.
--
-- Çarpışma: her tick mermi bir doğru parçası boyunca ilerler (hızlı mermi aradaki mobu atlamasın diye).
-- Parçanın etrafı uzamsal ızgaradan sorgulanır; mob merkezinin parçaya uzaklığı
-- (mermi HitRadius + mob HitboxRadius) içindeyse vuruş. Vuruşlar yol sırasına göre işlenir;
-- Pierce dolunca mermi o noktada biter. Aynı mob aynı mermiden iki kez hasar almaz.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)

export type Projectile = {
	Id: number, -- 0..65535, ağda kullanılır
	Index: number, -- Active dizisindeki yeri
	X: number,
	Y: number,
	Z: number,
	DirX: number,
	DirZ: number,
	Speed: number,
	Remaining: number, -- kalan menzil
	Pierce: number, -- kalan vuruş hakkı
	Damage: number,
	HitRadius: number,
	Source: Types.DamageSource,
	Hits: { number }, -- vurulan mob Uid'leri (mob tablosu havuzda yeniden kullanıldığı için Uid)
	HitCount: number,
	VisualId: string, -- sekmede istemciye yeni parça çizdirmek için
	BasePierce: number, -- sekince Pierce bu değere döner
	Bounces: number, -- kalan sekme hakkı (math.huge = süre dolana kadar)
	BounceRange: number, -- sekme hedefi arama yarıçapı
	BaseDamage: number, -- atıştaki taban hasar (sekme hasarı buna göre)
	BounceCount: number, -- şimdiye kadar yapılan sekme sayısı
	Lifetime: number, -- kalan ömür (sn); math.huge = sadece menzil bitirir
	NoHit: boolean, -- mobla çarpışmaz (sadece görsel)
	OnlyTargetUid: number, -- 0 değilse sadece bu Uid'li moba çarpar
	OnHit: ((mob: Types.Mob) -> ())?, -- vuruştan sonra (SwarmService çağırır)
	BossHitLimit: number, -- aynı atıştan aynı bossa en fazla vuruş (math.huge = sınırsız)
	VolleyHits: { [number]: number }?, -- atışın ortak sayacı: boss Uid -> vuruş
}

-- Vuruş: mermiyi ve mobu verir. Mermi daha uçabiliyorsa true dönmesi gerekmez; sistem Pierce'ı kendi düşer.
export type HitFn = (projectile: Projectile, mob: Types.Mob) -> ()
export type QueryFn = (position: Vector3, radius: number, out: { Types.Mob }) -> number
export type EndFn = (projectile: Projectile) -> ()
-- Sekme: mermi yeni bir Id ile yeni yöne döndü; istemcide eski parça biter, yenisi çizilir.
export type BounceFn = (projectile: Projectile, oldId: number) -> ()

local ProjectileSystem = {}
ProjectileSystem.__index = ProjectileSystem

-- En büyük mob/boss yarıçapı: sorgu çemberini bununla genişletiriz.
local MAX_MOB_RADIUS = 0
for _, mob in Config.Units do
	MAX_MOB_RADIUS = math.max(MAX_MOB_RADIUS, mob.HitboxRadius)
end

type SystemData = {
	Capacity: number,
	Active: { Projectile },
	ActiveCount: number,
	Free: { Projectile },
	FreeCount: number,
	NextId: number,
	-- tekrar kullanılan çalışma tabloları
	Candidates: { Types.Mob },
	HitMobs: { Types.Mob },
	HitT: { number },
}

export type ProjectileSystem = typeof(setmetatable({} :: SystemData, ProjectileSystem))

local function blank(): Projectile
	return {
		Id = 0,
		Index = 0,
		X = 0,
		Y = 0,
		Z = 0,
		DirX = 1,
		DirZ = 0,
		Speed = 0,
		Remaining = 0,
		Pierce = 0,
		Damage = 0,
		HitRadius = 0,
		Source = { Owner = nil, SourceId = "" },
		Hits = {},
		HitCount = 0,
		VisualId = "",
		BasePierce = 1,
		Bounces = 0,
		BounceRange = 0,
		BaseDamage = 0,
		BounceCount = 0,
		Lifetime = math.huge,
		NoHit = false,
		OnlyTargetUid = 0,
		OnHit = nil,
		BossHitLimit = math.huge,
		VolleyHits = nil,
	}
end

function ProjectileSystem.new(capacity: number): ProjectileSystem
	local free = table.create(capacity)
	for i = 1, capacity do
		free[i] = blank()
	end
	return setmetatable({
		Capacity = capacity,
		Active = table.create(capacity),
		ActiveCount = 0,
		Free = free,
		FreeCount = capacity,
		NextId = 0,
		Candidates = {},
		HitMobs = {},
		HitT = {},
	}, ProjectileSystem)
end

-- Yeni mermi. Havuz doluysa nil (mermi atılmaz; bütçe aşımı).
function ProjectileSystem.Spawn(
	self: ProjectileSystem,
	spec: Types.ProjectileSpec,
	source: Types.DamageSource
): Projectile?
	if self.FreeCount == 0 then
		return nil
	end
	local dx, dz = spec.Direction.X, spec.Direction.Z
	local length = math.sqrt(dx * dx + dz * dz)
	if length < 1e-6 or spec.Speed <= 0 or spec.Range <= 0 then
		return nil
	end
	local p = self.Free[self.FreeCount]
	self.Free[self.FreeCount] = nil
	self.FreeCount -= 1

	self.NextId = (self.NextId + 1) % 65536
	p.Id = self.NextId
	p.X, p.Y, p.Z = spec.Origin.X, spec.Origin.Y, spec.Origin.Z
	p.DirX, p.DirZ = dx / length, dz / length
	p.Speed = spec.Speed
	p.Remaining = spec.Range
	p.Pierce = math.max(math.floor(spec.Pierce), 1)
	p.Damage = spec.Damage
	p.HitRadius = math.max(spec.HitRadius, 0)
	p.Source = source
	table.clear(p.Hits)
	p.HitCount = 0
	p.VisualId = spec.VisualId
	p.BasePierce = p.Pierce
	p.Bounces = math.max(spec.Bounces or 0, 0)
	p.BounceRange = math.max(spec.BounceRange or 0, 0)
	p.BaseDamage = spec.Damage
	p.BounceCount = 0
	p.Lifetime = if spec.Lifetime and spec.Lifetime > 0 then spec.Lifetime else math.huge
	p.NoHit = spec.NoHit == true
	p.OnlyTargetUid = spec.OnlyTargetUid or 0
	p.OnHit = spec.OnHit
	p.BossHitLimit = spec.BossHitLimit or math.huge
	p.VolleyHits = spec.VolleyHits

	self.ActiveCount += 1
	p.Index = self.ActiveCount
	self.Active[self.ActiveCount] = p
	return p
end

function ProjectileSystem.Release(self: ProjectileSystem, p: Projectile)
	local last = self.Active[self.ActiveCount]
	self.Active[p.Index] = last
	last.Index = p.Index
	self.Active[self.ActiveCount] = nil
	self.ActiveCount -= 1
	self.FreeCount += 1
	self.Free[self.FreeCount] = p
end

function ProjectileSystem.Clear(self: ProjectileSystem)
	while self.ActiveCount > 0 do
		self:Release(self.Active[self.ActiveCount])
	end
end

local function alreadyHit(p: Projectile, uid: number): boolean
	for i = 1, p.HitCount do
		if p.Hits[i] == uid then
			return true
		end
	end
	return false
end

-- Atışın bossa vuruş hakkı doldu mu? Dolduysa mermi yine biter ama hasar vermez. Normal moblarda sınır yok.
local function claimHit(p: Projectile, mob: Types.Mob): boolean
	local volley = p.VolleyHits
	if volley == nil or Config.Bosses[mob.TypeId] == nil then
		return true
	end
	local count = volley[mob.Uid] or 0
	if count >= p.BossHitLimit then
		return false
	end
	volley[mob.Uid] = count + 1
	return true
end

-- Sekme hedefi: (x, z) noktasına BounceRange içinde en yakın, bu merminin henüz vurmadığı canlı mob.
local function findBounceTarget(self: ProjectileSystem, p: Projectile, x: number, z: number, query: QueryFn): Types.Mob?
	local candidates = self.Candidates
	local n = query(Vector3.new(x, p.Y, z), p.BounceRange, candidates)
	local best: Types.Mob? = nil
	local bestD = math.huge
	for k = 1, n do
		local mob = candidates[k]
		if mob.Alive and not alreadyHit(p, mob.Uid) then
			local dx, dz = mob.Position.X - x, mob.Position.Z - z
			local d = dx * dx + dz * dz
			if d < bestD then
				best, bestD = mob, d
			end
		end
	end
	return best
end

-- Tüm mermileri dt kadar ilerletir. onHit her vuruşta, onEarlyEnd mermi delme hakkı dolup
-- menzilden önce bittiğinde çağrılır (istemciye "bitti" göndermek için). onBounce (isteğe bağlı)
-- mermi sekip yeni Id ile yön değiştirdiğinde çağrılır.
function ProjectileSystem.Step(
	self: ProjectileSystem,
	dt: number,
	query: QueryFn,
	onHit: HitFn,
	onEarlyEnd: EndFn,
	onBounce: BounceFn?
)
	local candidates, hitMobs, hitT = self.Candidates, self.HitMobs, self.HitT
	local i = self.ActiveCount
	while i >= 1 do
		local p = self.Active[i]
		i -= 1

		-- Ömrü dolan mermi (ör. süreli sonsuz sekme) olduğu yerde biter.
		p.Lifetime -= dt
		if p.Lifetime <= 0 then
			onEarlyEnd(p)
			self:Release(p)
			continue
		end

		local travel = math.min(p.Speed * dt, p.Remaining)
		local x0, z0 = p.X, p.Z
		local midX, midZ = x0 + p.DirX * travel * 0.5, z0 + p.DirZ * travel * 0.5
		local reach = travel * 0.5 + p.HitRadius + MAX_MOB_RADIUS
		local n = if p.NoHit then 0 else query(Vector3.new(midX, p.Y, midZ), reach, candidates)

		-- Parça üstündeki vuruşları yol sırasına göre topla (küçük liste: ekleme sıralaması).
		local hits = 0
		for k = 1, n do
			local mob = candidates[k]
			if mob.Alive and (p.OnlyTargetUid == 0 or mob.Uid == p.OnlyTargetUid) and not alreadyHit(p, mob.Uid) then
				local mx, mz = mob.Position.X - x0, mob.Position.Z - z0
				local t = math.clamp(mx * p.DirX + mz * p.DirZ, 0, travel)
				local cx, cz = mx - p.DirX * t, mz - p.DirZ * t
				local limit = p.HitRadius + Config.Units[mob.TypeId].HitboxRadius
				if cx * cx + cz * cz <= limit * limit then
					hits += 1
					local j = hits
					while j > 1 and hitT[j - 1] > t do
						hitT[j] = hitT[j - 1]
						hitMobs[j] = hitMobs[j - 1]
						j -= 1
					end
					hitT[j] = t
					hitMobs[j] = mob
				end
			end
		end

		local ended = false
		local bounced = false
		for k = 1, hits do
			local mob = hitMobs[k]
			if mob.Alive then
				p.HitCount += 1
				p.Hits[p.HitCount] = mob.Uid
				if claimHit(p, mob) then
					onHit(p, mob)
				end
				p.Pierce -= 1
				if p.Pierce <= 0 then
					travel = hitT[k]
					ended = true
					-- Sekme hakkı varsa vurulan noktadan en yakın vurulmamış moba döner.
					if p.Bounces > 0 and onBounce then
						local hx, hz = x0 + p.DirX * travel, z0 + p.DirZ * travel
						local target = findBounceTarget(self, p, hx, hz, query)
						if target then
							local dx, dz = target.Position.X - hx, target.Position.Z - hz
							local length = math.sqrt(dx * dx + dz * dz)
							if length > 1e-6 then
								p.DirX, p.DirZ = dx / length, dz / length
							end
							p.X, p.Z = hx, hz
							p.Remaining = p.BounceRange
							p.Pierce = p.BasePierce
							-- Sekme hasarı (bütün seken silahlar): 1. sekme %70, sonrakiler %50 (taban hasara göre).
							p.Bounces -= 1
							p.BounceCount += 1
							p.Damage = p.BaseDamage
								* (
									if p.BounceCount == 1
										then Config.StatRules.BounceFirstMultiplier
										else Config.StatRules.BounceRestMultiplier
								)
							local oldId = p.Id
							self.NextId = (self.NextId + 1) % 65536
							p.Id = self.NextId
							ended = false
							bounced = true
							onBounce(p, oldId)
						end
					end
					break
				end
			end
		end
		for k = 1, hits do
			hitMobs[k] = nil :: any
		end

		if bounced then
			continue
		end
		p.X += p.DirX * travel
		p.Z += p.DirZ * travel
		p.Remaining -= travel
		if ended then
			onEarlyEnd(p)
			self:Release(p)
		elseif p.Remaining <= 1e-6 then
			self:Release(p)
		end
	end
end

return ProjectileSystem
