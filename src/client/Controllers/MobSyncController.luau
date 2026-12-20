--!strict
-- İstemci tarafı mob durumu: sunucudan gelen olay ve snapshot paketlerini çözer, her slot için
-- son iki konumu ve zamanını tutar. Çizim (MobRenderer, F1-5) bunu okuyup interpolasyon yapar.
-- Burada Instance yaratılmaz ve hiçbir şey çizilmez.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local MobProtocol = require(ReplicatedStorage.Shared.Net.MobProtocol)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)

local STEP = 1 / Config.Swarm.TickRate
-- Sunucuda tek tick'te bundan uzun yer değiştiren mob (geri yakına alınma, ışınlanma) kaydırılmaz, yerine konur.
local SNAP_DISTANCE_SQ = Config.Swarm.InterpolationSnapDistance ^ 2

export type ClientMob = {
	Slot: number,
	Uid: number,
	TypeId: string,
	Alive: boolean,
	PreviousPosition: Vector3,
	Position: Vector3, -- en son gelen konum
	PreviousTime: number,
	UpdateTime: number, -- en son konumun geldiği an (os.clock)
	-- PreviousPosition -> Position kaydırmasının süresi (sn): ölçülen snapshot aralığı.
	Duration: number,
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
				Duration = STEP,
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
			mob.Duration = STEP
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
-- Snapshot'lar arası ölçülen süre (yumuşatılmış). Telefonda paketler düzensiz gelir; kaydırma süresi buna
-- uyar, böylece mob geç pakette durup erken pakette sıçramaz.
local snapshotInterval = STEP
local function onSnapshotEntry(slot: number, x: number, y: number, z: number)
	local mob = mobsBySlot[slot]
	if mob and mob.Alive then
		local target = Vector3.new(x, y, z)
		-- Kaydırma mobun ekranda o an durduğu yerden başlar (paket erken ya da geç gelse de sıçrama yok).
		local alpha = math.clamp((snapshotTime - mob.UpdateTime) / mob.Duration, 0, 1)
		local from = mob.PreviousPosition:Lerp(mob.Position, alpha)
		local jump = target - from
		if jump.X * jump.X + jump.Z * jump.Z > SNAP_DISTANCE_SQ then
			from = target
		end
		mob.PreviousPosition = from
		mob.Position = target
		mob.PreviousTime = mob.UpdateTime
		mob.UpdateTime = snapshotTime
		mob.Duration = snapshotInterval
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
		local now = os.clock()
		if seq ~= lastSeq then
			-- Aynı seq'in ikinci parçası aralığı bozmasın; sadece yeni tick'te ölçülür.
			if lastSeq ~= -1 then
				local measured = math.clamp(now - snapshotTime, STEP * 0.5, STEP * 3)
				snapshotInterval = math.clamp(snapshotInterval + (measured - snapshotInterval) * 0.1, STEP, STEP * 1.5)
			end
			snapshotTime = now
		end
		lastSeq = seq
		stats.Snapshots += 1
		MobProtocol.DecodeSnapshot(packet, onSnapshotEntry)
	end)
end

function MobSyncController:Start() end

return MobSyncController
