--!strict
-- Sunucu -> istemci mob çoğaltma. SwarmService her tick sonunda Flush çağırır:
--   1) O tick'teki doğum/ölümler tek bir güvenilir paket (MobEvents),
--   2) Tüm canlı mob konumları 100'lük parçalar halinde UnreliableRemoteEvent (MobSnapshot).
-- Mob başına RemoteEvent yok. Oyuna sonradan girene o anki tüm moblar doğum olarak gönderilir.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MobProtocol = require(ReplicatedStorage.Shared.Net.MobProtocol)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)

local MobReplicator = {}

local pendingSpawns: { Types.Mob } = {}
local pendingSpawnCount = 0
local pendingDespawns: { number } = {} -- slot, uid, slot, uid ...
local pendingDespawnCount = 0
local pendingClear = false
local seq = 0
local bytesSent = 0 -- oyuncu başına (hepsine aynı veri gider)

function MobReplicator.OnSpawn(mob: Types.Mob)
	pendingSpawnCount += 1
	pendingSpawns[pendingSpawnCount] = mob
end

-- Mob havuza dönmeden ÖNCE çağrılmalı (uid hâlâ geçerli).
function MobReplicator.OnDespawn(mob: Types.Mob)
	-- Aynı tick'te doğup ölen mob: doğumu hiç göndermeyelim.
	for i = 1, pendingSpawnCount do
		if pendingSpawns[i] == mob then
			pendingSpawns[i] = pendingSpawns[pendingSpawnCount]
			pendingSpawns[pendingSpawnCount] = nil
			pendingSpawnCount -= 1
			return
		end
	end
	pendingDespawnCount += 1
	pendingDespawns[pendingDespawnCount * 2 - 1] = mob.Slot
	pendingDespawns[pendingDespawnCount * 2] = mob.Uid
end

function MobReplicator.OnClear()
	pendingClear = true
	table.clear(pendingSpawns)
	pendingSpawnCount = 0
	table.clear(pendingDespawns)
	pendingDespawnCount = 0
end

-- Tick sonunda çağrılır. mobs[1..count] canlı moblar.
function MobReplicator.Flush(mobs: { Types.Mob }, count: number)
	if pendingClear or pendingSpawnCount > 0 or pendingDespawnCount > 0 then
		-- Doğum kaydı mobun o anki konumunu taşır (doğduğu tick'te hareket etmiş olabilir).
		local packet = MobProtocol.EncodeEvents(
			pendingClear,
			pendingSpawns,
			pendingSpawnCount,
			pendingDespawns,
			pendingDespawnCount
		)
		Remotes.MobEvents:FireAllClients(packet)
		bytesSent += buffer.len(packet)
		pendingClear = false
		table.clear(pendingSpawns)
		pendingSpawnCount = 0
		table.clear(pendingDespawns)
		pendingDespawnCount = 0
	end

	if count == 0 then
		return
	end
	seq = (seq + 1) % 65536
	local first = 1
	while first <= count do
		local last = math.min(first + MobProtocol.MAX_PER_SNAPSHOT - 1, count)
		local packet = MobProtocol.EncodeSnapshot(seq, mobs, first, last)
		Remotes.MobSnapshot:FireAllClients(packet)
		bytesSent += buffer.len(packet)
		first = last + 1
	end
end

-- Yeni gelen oyuncuya o anki tüm mobları gönderir (önce temizle, sonra hepsini doğur).
function MobReplicator.SendFullState(player: Player, mobs: { Types.Mob }, count: number)
	local packet = MobProtocol.EncodeEvents(true, mobs, count, {}, 0)
	Remotes.MobEvents:FireClient(player, packet)
end

-- Son çağrıdan beri bir oyuncuya gönderilen bayt (ham buffer boyutu; Roblox ayrıca sıkıştırır).
function MobReplicator.TakeBytesSent(): number
	local value = bytesSent
	bytesSent = 0
	return value
end

return MobReplicator
