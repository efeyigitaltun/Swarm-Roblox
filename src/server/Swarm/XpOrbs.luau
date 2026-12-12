--!strict
-- Yerdeki XP orb'ları: düz tablo, havuzdan, Instance yok.
-- Mob ölünce doğar; bir oyuncu PickupRange içine girince toplanır ve XP TAKIMA yazılır.
-- Havuz doluysa yeni değer rastgele bir orb'a eklenir (XP kaybolmaz, orb sayısı sınırlı kalır).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local OrbProtocol = require(ReplicatedStorage.Shared.Net.OrbProtocol)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)

export type Orb = {
	Id: number,
	Index: number,
	Position: Vector3,
	Value: number,
}

export type CollectFn = (orb: Orb, player: Player) -> ()
export type RangeFn = (player: Player) -> number

local XpOrbs = {}
XpOrbs.__index = XpOrbs

type Data = {
	Active: { Orb },
	ActiveCount: number,
	Free: { Orb },
	FreeCount: number,
	NextId: number,
	Random: Random,
	-- ağ: tick boyunca yazılan kayıtlar
	Work: buffer,
	Offset: number,
	BytesSent: number,
}

export type XpOrbs = typeof(setmetatable({} :: Data, XpOrbs))

local WORK_CAPACITY = 4096

function XpOrbs.new(capacity: number): XpOrbs
	local free = table.create(capacity)
	for i = 1, capacity do
		free[i] = { Id = 0, Index = 0, Position = Vector3.zero, Value = 0 }
	end
	return setmetatable({
		Active = table.create(capacity),
		ActiveCount = 0,
		Free = free,
		FreeCount = capacity,
		NextId = 0,
		Random = Random.new(),
		Work = buffer.create(WORK_CAPACITY),
		Offset = 0,
		BytesSent = 0,
	}, XpOrbs)
end

local function send(self: XpOrbs)
	if self.Offset == 0 then
		return
	end
	local packet = buffer.create(self.Offset)
	buffer.copy(packet, 0, self.Work, 0, self.Offset)
	Remotes.OrbEvents:FireAllClients(packet)
	self.BytesSent += self.Offset
	self.Offset = 0
end

local function reserve(self: XpOrbs, size: number)
	if self.Offset + size > WORK_CAPACITY then
		send(self)
	end
end

function XpOrbs.Spawn(self: XpOrbs, position: Vector3, value: number)
	if value <= 0 then
		return
	end
	if self.FreeCount == 0 then
		-- Havuz dolu: değeri var olan bir orb'a ekle.
		local orb = self.Active[self.Random:NextInteger(1, self.ActiveCount)]
		orb.Value += value
		return
	end
	local orb = self.Free[self.FreeCount]
	self.Free[self.FreeCount] = nil
	self.FreeCount -= 1
	self.NextId = (self.NextId + 1) % 65536
	orb.Id = self.NextId
	orb.Position = position
	orb.Value = value
	self.ActiveCount += 1
	orb.Index = self.ActiveCount
	self.Active[self.ActiveCount] = orb

	reserve(self, OrbProtocol.SPAWN_SIZE)
	self.Offset = OrbProtocol.WriteSpawn(self.Work, self.Offset, orb.Id, orb.Value, position)
end

local function release(self: XpOrbs, orb: Orb)
	local last = self.Active[self.ActiveCount]
	self.Active[orb.Index] = last
	last.Index = orb.Index
	self.Active[self.ActiveCount] = nil
	self.ActiveCount -= 1
	self.FreeCount += 1
	self.Free[self.FreeCount] = orb
end

-- Oyuncuların menzilindeki orb'ları toplar (XZ düzleminde). onCollect her toplanan orb için.
function XpOrbs.Collect(
	self: XpOrbs,
	players: { Player },
	positions: { [Player]: Vector3 },
	rangeOf: RangeFn,
	onCollect: CollectFn
)
	if self.ActiveCount == 0 then
		return
	end
	for _, player in players do
		local pos = positions[player]
		if pos then
			local range = rangeOf(player)
			local rangeSq = range * range
			local i = self.ActiveCount
			while i >= 1 do
				local orb = self.Active[i]
				i -= 1
				local dx, dz = orb.Position.X - pos.X, orb.Position.Z - pos.Z
				if dx * dx + dz * dz <= rangeSq then
					onCollect(orb, player)
					reserve(self, OrbProtocol.COLLECT_SIZE)
					self.Offset = OrbProtocol.WriteCollect(self.Work, self.Offset, orb.Id, player.UserId)
					release(self, orb)
				end
			end
		end
	end
end

-- Yerdeki tüm orb'ları toplar (boss gelişi): her orb en yakın oyuncuya gider.
function XpOrbs.CollectAll(self: XpOrbs, players: { Player }, positions: { [Player]: Vector3 }, onCollect: CollectFn)
	while self.ActiveCount > 0 do
		local orb = self.Active[self.ActiveCount]
		local best: Player? = nil
		local bestSq = math.huge
		for _, player in players do
			local pos = positions[player]
			if pos then
				local dx, dz = orb.Position.X - pos.X, orb.Position.Z - pos.Z
				local sq = dx * dx + dz * dz
				if sq < bestSq then
					best, bestSq = player, sq
				end
			end
		end
		if best == nil then
			return
		end
		onCollect(orb, best)
		reserve(self, OrbProtocol.COLLECT_SIZE)
		self.Offset = OrbProtocol.WriteCollect(self.Work, self.Offset, orb.Id, best.UserId)
		release(self, orb)
	end
end

function XpOrbs.Clear(self: XpOrbs)
	while self.ActiveCount > 0 do
		release(self, self.Active[self.ActiveCount])
	end
	self.Offset = 0
	reserve(self, OrbProtocol.CLEAR_SIZE)
	self.Offset = OrbProtocol.WriteClear(self.Work, self.Offset)
end

-- Tick sonunda: birikmiş kayıtları gönder.
function XpOrbs.Flush(self: XpOrbs)
	send(self)
end

-- Sonradan gelen oyuncuya yerdeki tüm orb'lar.
function XpOrbs.SendFullState(self: XpOrbs, player: Player)
	local size = OrbProtocol.CLEAR_SIZE + OrbProtocol.SPAWN_SIZE * self.ActiveCount
	local packet = buffer.create(size)
	local offset = OrbProtocol.WriteClear(packet, 0)
	for i = 1, self.ActiveCount do
		local orb = self.Active[i]
		offset = OrbProtocol.WriteSpawn(packet, offset, orb.Id, orb.Value, orb.Position)
	end
	Remotes.OrbEvents:FireClient(player, packet)
end

function XpOrbs.TakeBytesSent(self: XpOrbs): number
	local value = self.BytesSent
	self.BytesSent = 0
	return value
end

return XpOrbs
