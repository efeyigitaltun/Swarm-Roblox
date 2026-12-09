--!strict
-- İstemci tarafı mob durumu: sunucudan gelen olay ve snapshot paketlerini çözer, her slot için
-- son iki konumu ve zamanını tutar. Çizim (MobRenderer, F1-5) bunu okuyup interpolasyon yapar.
-- Burada Instance yaratılmaz ve hiçbir şey çizilmez.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MobProtocol = require(ReplicatedStorage.Shared.Net.MobProtocol)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)

export type ClientMob = {
	Slot: number,
	Uid: number,
	TypeId: string,
	Alive: boolean,
	PreviousPosition: Vector3,
	Position: Vector3, -- en son gelen konum
	PreviousTime: number,
	UpdateTime: number, -- en son konumun geldiği an (os.clock)
}

export type Listener = (mob: ClientMob) -> ()

local MobSyncController = {
	Name = "MobSyncController",
}

local mobsBySlot: { [number]: ClientMob } = {}
local aliveCount = 0
local lastSeq = -1
local spawnListeners: { Listener } = {}
local despawnListeners: { Listener } = {}
local stats = { Snapshots = 0, Events = 0, Bytes = 0, Dropped = 0 }

local function notify(listeners: { Listener }, mob: ClientMob)
	for _, listener in listeners do
		task.spawn(listener, mob)
	end
end

local function despawnSlot(slot: number)
	local mob = mobsBySlot[slot]
	if mob and mob.Alive then
		mob.Alive = false
		aliveCount -= 1
		notify(despawnListeners, mob)
	end
end

local handlers: MobProtocol.EventHandlers = {
	Spawn = function(slot, uid, typeId, x, y, z)
		despawnSlot(slot)
		local now = os.clock()
		local position = Vector3.new(x, y, z)
		local mob = mobsBySlot[slot]
		if mob == nil then
			mob = {
				Slot = slot,
				Uid = uid,
				TypeId = typeId,
				Alive = true,
				PreviousPosition = position,
				Position = position,
				PreviousTime = now,
				UpdateTime = now,
			}
			mobsBySlot[slot] = mob
		else
			-- Slot tablosu yeniden kullanılır (istemcide de tablo çöpü üretmeyelim).
			mob.Uid = uid
			mob.TypeId = typeId
			mob.Alive = true
			mob.PreviousPosition = position
			mob.Position = position
			mob.PreviousTime = now
			mob.UpdateTime = now
		end
		aliveCount += 1
		notify(spawnListeners, mob :: ClientMob)
	end,
	Despawn = function(slot, uid)
		local mob = mobsBySlot[slot]
		if mob and mob.Uid == uid then
			despawnSlot(slot)
		end
	end,
	Clear = function()
		for slot in mobsBySlot do
			despawnSlot(slot)
		end
	end,
}

local snapshotTime = 0
local function onSnapshotEntry(slot: number, x: number, y: number, z: number)
	local mob = mobsBySlot[slot]
	if mob and mob.Alive then
		mob.PreviousPosition = mob.Position
		mob.PreviousTime = mob.UpdateTime
		mob.Position = Vector3.new(x, y, z)
		mob.UpdateTime = snapshotTime
	end
end

-- Herkese açık API -------------------------------------------------------------------------

-- Slot -> mob. Ölü slotlar da tabloda kalır (Alive = false); döngüde kontrol edin.
function MobSyncController.GetMobs(_self: typeof(MobSyncController)): { [number]: ClientMob }
	return mobsBySlot
end

function MobSyncController.GetAliveCount(_self: typeof(MobSyncController)): number
	return aliveCount
end

function MobSyncController.OnSpawn(_self: typeof(MobSyncController), listener: Listener)
	table.insert(spawnListeners, listener)
end

function MobSyncController.OnDespawn(_self: typeof(MobSyncController), listener: Listener)
	table.insert(despawnListeners, listener)
end

-- Son çağrıdan beri alınan paket istatistiği; çağrı sıfırlar.
function MobSyncController.TakeStats(_self: typeof(MobSyncController))
	local copy = table.clone(stats)
	stats.Snapshots, stats.Events, stats.Bytes, stats.Dropped = 0, 0, 0, 0
	return copy
end

function MobSyncController:Init()
	Remotes.MobEvents.OnClientEvent:Connect(function(packet: buffer)
		if typeof(packet) ~= "buffer" then
			return
		end
		stats.Events += 1
		stats.Bytes += buffer.len(packet)
		MobProtocol.DecodeEvents(packet, handlers)
	end)
	Remotes.MobSnapshot.OnClientEvent:Connect(function(packet: buffer)
		if typeof(packet) ~= "buffer" or buffer.len(packet) < MobProtocol.SNAPSHOT_HEADER then
			return
		end
		stats.Bytes += buffer.len(packet)
		local seq = buffer.readu16(packet, 0)
		-- Aynı seq'in ikinci parçası kabul; daha eski seq (geç gelen paket) atılır.
		if lastSeq ~= -1 and seq ~= lastSeq and not MobProtocol.IsNewer(seq, lastSeq) then
			stats.Dropped += 1
			return
		end
		lastSeq = seq
		stats.Snapshots += 1
		snapshotTime = os.clock()
		MobProtocol.DecodeSnapshot(packet, onSnapshotEntry)
	end)
end

function MobSyncController:Start() end

return MobSyncController
