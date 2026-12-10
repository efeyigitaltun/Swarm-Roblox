--!strict
-- XP orb'larının ağ formatı. Orb sunucuda veridir; istemci sadece çizer.
-- Bir tick'teki kayıtlar tek buffer'da, güvenilir RemoteEvent (OrbEvents) ile gider.
--
--   SPAWN   u8 1, u16 id, u16 value, i16 x, i16 y, i16 z   (11 bayt)
--   COLLECT u8 2, u16 id, f64 userId                       (11 bayt; istemci orb'u toplayana uçurur)
--   CLEAR   u8 3                                           (1 bayt)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MobProtocol = require(ReplicatedStorage.Shared.Net.MobProtocol)

local OrbProtocol = {}

OrbProtocol.SPAWN = 1
OrbProtocol.COLLECT = 2
OrbProtocol.CLEAR = 3
OrbProtocol.SPAWN_SIZE = 11
OrbProtocol.COLLECT_SIZE = 11
OrbProtocol.CLEAR_SIZE = 1

local quantize = MobProtocol.Quantize
local dequantize = MobProtocol.Dequantize

function OrbProtocol.WriteSpawn(b: buffer, offset: number, id: number, value: number, position: Vector3): number
	buffer.writeu8(b, offset, OrbProtocol.SPAWN)
	buffer.writeu16(b, offset + 1, id)
	buffer.writeu16(b, offset + 3, math.clamp(math.round(value), 0, 65535))
	buffer.writei16(b, offset + 5, quantize(position.X))
	buffer.writei16(b, offset + 7, quantize(position.Y))
	buffer.writei16(b, offset + 9, quantize(position.Z))
	return offset + OrbProtocol.SPAWN_SIZE
end

function OrbProtocol.WriteCollect(b: buffer, offset: number, id: number, userId: number): number
	buffer.writeu8(b, offset, OrbProtocol.COLLECT)
	buffer.writeu16(b, offset + 1, id)
	buffer.writef64(b, offset + 3, userId)
	return offset + OrbProtocol.COLLECT_SIZE
end

function OrbProtocol.WriteClear(b: buffer, offset: number): number
	buffer.writeu8(b, offset, OrbProtocol.CLEAR)
	return offset + OrbProtocol.CLEAR_SIZE
end

export type Handlers = {
	Spawn: (id: number, value: number, x: number, y: number, z: number) -> (),
	Collect: (id: number, userId: number) -> (),
	Clear: () -> (),
}

-- Bozuk/bilinmeyen kayıtta durur, false döner (hata fırlatmaz).
function OrbProtocol.Decode(b: buffer, handlers: Handlers): boolean
	local length = buffer.len(b)
	local offset = 0
	while offset < length do
		local kind = buffer.readu8(b, offset)
		if kind == OrbProtocol.SPAWN then
			if offset + OrbProtocol.SPAWN_SIZE > length then
				return false
			end
			handlers.Spawn(
				buffer.readu16(b, offset + 1),
				buffer.readu16(b, offset + 3),
				dequantize(buffer.readi16(b, offset + 5)),
				dequantize(buffer.readi16(b, offset + 7)),
				dequantize(buffer.readi16(b, offset + 9))
			)
			offset += OrbProtocol.SPAWN_SIZE
		elseif kind == OrbProtocol.COLLECT then
			if offset + OrbProtocol.COLLECT_SIZE > length then
				return false
			end
			handlers.Collect(buffer.readu16(b, offset + 1), buffer.readf64(b, offset + 3))
			offset += OrbProtocol.COLLECT_SIZE
		elseif kind == OrbProtocol.CLEAR then
			handlers.Clear()
			offset += OrbProtocol.CLEAR_SIZE
		else
			return false
		end
	end
	return true
end

return OrbProtocol
