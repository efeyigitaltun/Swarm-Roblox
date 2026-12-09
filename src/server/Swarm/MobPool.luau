--!strict
-- Mob havuzu: tüm mob tabloları run başında bir kez yaratılır, sonra hep yeniden kullanılır.
-- Canlı moblar `Active` dizisinde sıkı tutulur (delik yok); ölen mob dizinin sonundakiyle yer değiştirip çıkar.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)

local MobPool = {}
MobPool.__index = MobPool

type PoolData = {
	Capacity: number,
	Active: { Types.Mob }, -- 1..ActiveCount canlı
	ActiveCount: number,
	Free: { Types.Mob },
	IndexOf: { [Types.Mob]: number },
	NextUid: number,
	Reused: number, -- istatistik: havuzdan yeniden kullanılan mob sayısı
}

export type MobPool = typeof(setmetatable({} :: PoolData, MobPool))

local function blankMob(slot: number): Types.Mob
	return {
		Slot = slot,
		Uid = 0,
		TypeId = "",
		Position = Vector3.zero,
		Health = 0,
		MaxHealth = 0,
		TargetUserId = nil,
		Alive = false,
		SpawnTime = 0,
		NextContactTime = 0,
		State = {},
	}
end

function MobPool.new(capacity: number): MobPool
	local free = table.create(capacity)
	-- Ters sırayla: ilk doğan mob 1. slotu alsın.
	for i = 1, capacity do
		free[i] = blankMob(capacity - i + 1)
	end
	return setmetatable({
		Capacity = capacity,
		Active = table.create(capacity),
		ActiveCount = 0,
		Free = free,
		IndexOf = {},
		NextUid = 0,
		Reused = 0,
	}, MobPool)
end

function MobPool.IsFull(self: MobPool): boolean
	return self.ActiveCount >= self.Capacity
end

-- Havuzdan bir mob alır ve doldurur. Havuz doluysa nil döner.
function MobPool.Spawn(self: MobPool, typeId: string, position: Vector3, maxHealth: number, now: number): Types.Mob?
	local free = self.Free
	local mob = free[#free]
	if mob == nil then
		return nil
	end
	free[#free] = nil
	if mob.Uid ~= 0 then
		self.Reused += 1
	end

	self.NextUid += 1
	mob.Uid = self.NextUid
	mob.TypeId = typeId
	mob.Position = position
	mob.Health = maxHealth
	mob.MaxHealth = maxHealth
	mob.TargetUserId = nil
	mob.Alive = true
	mob.SpawnTime = now
	mob.NextContactTime = 0
	table.clear(mob.State)

	local count = self.ActiveCount + 1
	self.ActiveCount = count
	self.Active[count] = mob
	self.IndexOf[mob] = count
	return mob
end

-- Mobu havuza geri verir. Zaten ölü ise bir şey yapmaz.
function MobPool.Despawn(self: MobPool, mob: Types.Mob)
	local index = self.IndexOf[mob]
	if index == nil then
		return
	end
	mob.Alive = false
	local last = self.ActiveCount
	local lastMob = self.Active[last]
	self.Active[index] = lastMob
	self.IndexOf[lastMob] = index
	self.Active[last] = nil
	self.IndexOf[mob] = nil
	self.ActiveCount = last - 1
	table.insert(self.Free, mob)
end

-- Tüm canlı mobları havuza döndürür (run sonu).
function MobPool.Clear(self: MobPool)
	for i = self.ActiveCount, 1, -1 do
		self:Despawn(self.Active[i])
	end
end

return MobPool
