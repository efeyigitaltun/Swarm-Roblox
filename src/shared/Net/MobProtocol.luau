--!strict
-- Mob ağ protokolü: sunucu ve istemcinin ortak kodlama/çözme fonksiyonları. Saf fonksiyonlar,
-- Instance'a dokunmaz; test edilebilir.
--
-- Snapshot (UnreliableRemoteEvent, her tick, kaybolabilir):
--   u16 seq | u8 count | count x (u16 slot, i16 x, i16 y, i16 z)        = 3 + 8 * count bayt
--   Bir pakette en fazla MAX_PER_SNAPSHOT mob; fazlası birden çok pakete bölünür (1000 bayt sınırı).
--
-- Events (RemoteEvent, güvenilir, sıralı):
--   tekrar eden kayıtlar, her biri u8 tür ile başlar:
--   SPAWN   : u16 slot, u32 uid, u16 typeIndex, i16 x, i16 y, i16 z   (15 bayt)
--   DESPAWN : u16 slot, u32 uid                                       (7 bayt)
--   CLEAR   : (1 bayt) istemci tüm mobları silsin
--
-- Konumlar 1/8 stud hassasiyetle i16'ya sığdırılır: ±4096 stud.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local MobProtocol = {}

MobProtocol.POSITION_SCALE = 8
MobProtocol.MAX_PER_SNAPSHOT = 100
MobProtocol.SNAPSHOT_HEADER = 3
MobProtocol.SNAPSHOT_ENTRY = 8

MobProtocol.EVENT_SPAWN = 1
MobProtocol.EVENT_DESPAWN = 2
MobProtocol.EVENT_CLEAR = 3
MobProtocol.SPAWN_SIZE = 15
MobProtocol.DESPAWN_SIZE = 7

-- Mob ve boss tipleri ağda sayıyla gider. Sıra ID'lerin alfabetik sırası: sunucu ve istemci aynı
-- Config'i gördüğü için aynı tabloyu üretir.
local typeIds: { string } = {}
for id in Config.Units do
	table.insert(typeIds, id)
end
table.sort(typeIds)
local typeIndexOf: { [string]: number } = {}
for index, id in typeIds do
	typeIndexOf[id] = index
end
MobProtocol.TypeIds = table.freeze(typeIds)
MobProtocol.TypeIndexOf = table.freeze(typeIndexOf)

local SCALE = MobProtocol.POSITION_SCALE
local LIMIT = 32767

local function quantize(value: number): number
	return math.clamp(math.round(value * SCALE), -LIMIT, LIMIT)
end

local function dequantize(value: number): number
	return value / SCALE
end

MobProtocol.Quantize = quantize
MobProtocol.Dequantize = dequantize

-- Snapshot -----------------------------------------------------------------------------

-- mobs[first..last] için bir snapshot paketi (last - first + 1 <= MAX_PER_SNAPSHOT).
function MobProtocol.EncodeSnapshot(seq: number, mobs: { any }, first: number, last: number): buffer
	local count = last - first + 1
	assert(count >= 0 and count <= MobProtocol.MAX_PER_SNAPSHOT, "snapshot mob sayısı sınır dışında")
	local b = buffer.create(MobProtocol.SNAPSHOT_HEADER + MobProtocol.SNAPSHOT_ENTRY * count)
	buffer.writeu16(b, 0, seq % 65536)
	buffer.writeu8(b, 2, count)
	local offset = MobProtocol.SNAPSHOT_HEADER
	for i = first, last do
		local mob = mobs[i]
		local p: Vector3 = mob.Position
		buffer.writeu16(b, offset, mob.Slot)
		buffer.writei16(b, offset + 2, quantize(p.X))
		buffer.writei16(b, offset + 4, quantize(p.Y))
		buffer.writei16(b, offset + 6, quantize(p.Z))
		offset += MobProtocol.SNAPSHOT_ENTRY
	end
	return b
end

export type SnapshotFn = (slot: number, x: number, y: number, z: number) -> ()

-- Paketi çözer, her mob için onEntry çağırır. seq döner. Bozuk paket hata fırlatmaz, -1 döner.
function MobProtocol.DecodeSnapshot(b: buffer, onEntry: SnapshotFn): number
	local length = buffer.len(b)
	if length < MobProtocol.SNAPSHOT_HEADER then
		return -1
	end
	local seq = buffer.readu16(b, 0)
	local count = buffer.readu8(b, 2)
	if length < MobProtocol.SNAPSHOT_HEADER + count * MobProtocol.SNAPSHOT_ENTRY then
		return -1
	end
	local offset = MobProtocol.SNAPSHOT_HEADER
	for _ = 1, count do
		onEntry(
			buffer.readu16(b, offset),
			dequantize(buffer.readi16(b, offset + 2)),
			dequantize(buffer.readi16(b, offset + 4)),
			dequantize(buffer.readi16(b, offset + 6))
		)
		offset += MobProtocol.SNAPSHOT_ENTRY
	end
	return seq
end

-- seq a, b'den yeni mi? (u16 sarmasına dayanıklı)
function MobProtocol.IsNewer(a: number, b: number): boolean
	local diff = (a - b) % 65536
	return diff ~= 0 and diff < 32768
end

-- Events -------------------------------------------------------------------------------

-- spawns: doğan mob tabloları; despawns: { slot1, uid1, slot2, uid2, ... } düz dizi.
function MobProtocol.EncodeEvents(
	clear: boolean,
	spawns: { any },
	spawnCount: number,
	despawns: { number },
	despawnCount: number
): buffer
	local size = (if clear then 1 else 0)
		+ despawnCount * MobProtocol.DESPAWN_SIZE
		+ spawnCount * MobProtocol.SPAWN_SIZE
	local b = buffer.create(size)
	local offset = 0
	if clear then
		buffer.writeu8(b, offset, MobProtocol.EVENT_CLEAR)
		offset += 1
	end
	-- Önce ölümler: aynı tick'te aynı slot boşalıp yeniden dolabilir.
	for i = 1, despawnCount do
		buffer.writeu8(b, offset, MobProtocol.EVENT_DESPAWN)
		buffer.writeu16(b, offset + 1, despawns[i * 2 - 1])
		buffer.writeu32(b, offset + 3, despawns[i * 2])
		offset += MobProtocol.DESPAWN_SIZE
	end
	for i = 1, spawnCount do
		local mob = spawns[i]
		local p: Vector3 = mob.Position
		buffer.writeu8(b, offset, MobProtocol.EVENT_SPAWN)
		buffer.writeu16(b, offset + 1, mob.Slot)
		buffer.writeu32(b, offset + 3, mob.Uid)
		buffer.writeu16(b, offset + 7, typeIndexOf[mob.TypeId])
		buffer.writei16(b, offset + 9, quantize(p.X))
		buffer.writei16(b, offset + 11, quantize(p.Y))
		buffer.writei16(b, offset + 13, quantize(p.Z))
		offset += MobProtocol.SPAWN_SIZE
	end
	return b
end

export type EventHandlers = {
	Spawn: (slot: number, uid: number, typeId: string, x: number, y: number, z: number) -> (),
	Despawn: (slot: number, uid: number) -> (),
	Clear: () -> (),
}

-- Olay paketini çözer. Bozuk veya bilinmeyen kayıtta durur, false döner.
function MobProtocol.DecodeEvents(b: buffer, handlers: EventHandlers): boolean
	local length = buffer.len(b)
	local offset = 0
	while offset < length do
		local kind = buffer.readu8(b, offset)
		if kind == MobProtocol.EVENT_CLEAR then
			handlers.Clear()
			offset += 1
		elseif kind == MobProtocol.EVENT_DESPAWN and offset + MobProtocol.DESPAWN_SIZE <= length then
			handlers.Despawn(buffer.readu16(b, offset + 1), buffer.readu32(b, offset + 3))
			offset += MobProtocol.DESPAWN_SIZE
		elseif kind == MobProtocol.EVENT_SPAWN and offset + MobProtocol.SPAWN_SIZE <= length then
			local typeId = typeIds[buffer.readu16(b, offset + 7)]
			if typeId == nil then
				return false
			end
			handlers.Spawn(
				buffer.readu16(b, offset + 1),
				buffer.readu32(b, offset + 3),
				typeId,
				dequantize(buffer.readi16(b, offset + 9)),
				dequantize(buffer.readi16(b, offset + 11)),
				dequantize(buffer.readi16(b, offset + 13))
			)
			offset += MobProtocol.SPAWN_SIZE
		else
			return false
		end
	end
	return true
end

return MobProtocol
