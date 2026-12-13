--!strict
-- Hasar sayıları ağ formatı (UnreliableRemoteEvent DamageNumbers, tick başına oyuncuya bir paket).
-- Sadece görsel: kaybolursa bir şey bozulmaz.
--
--   u8 count | count x (u16 typeIndex, i16 x, i16 y, i16 z, u32 damage, u8 flags)   = 1 + 13 * count bayt
--   flags: 1 = kritik, 2 = takım arkadaşının hasarı
-- Konum MobProtocol ölçeğinde (1/8 stud), tip numarası MobProtocol.TypeIndexOf.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MobProtocol = require(ReplicatedStorage.Shared.Net.MobProtocol)

local DamageProtocol = {}

DamageProtocol.HEADER = 1
DamageProtocol.ENTRY = 13
DamageProtocol.FLAG_CRIT = 1
DamageProtocol.FLAG_TEAMMATE = 2

export type Entry = {
	TypeIndex: number,
	X: number,
	Y: number,
	Z: number,
	Damage: number,
	Flags: number,
}

local quantize = MobProtocol.Quantize
local dequantize = MobProtocol.Dequantize

-- entries[1..count] tek pakette (count <= 255).
function DamageProtocol.Encode(entries: { Entry }, count: number): buffer
	count = math.min(count, 255)
	local b = buffer.create(DamageProtocol.HEADER + DamageProtocol.ENTRY * count)
	buffer.writeu8(b, 0, count)
	local offset = DamageProtocol.HEADER
	for i = 1, count do
		local e = entries[i]
		buffer.writeu16(b, offset, e.TypeIndex)
		buffer.writei16(b, offset + 2, quantize(e.X))
		buffer.writei16(b, offset + 4, quantize(e.Y))
		buffer.writei16(b, offset + 6, quantize(e.Z))
		buffer.writeu32(b, offset + 8, math.clamp(math.round(e.Damage), 1, 4294967295))
		buffer.writeu8(b, offset + 12, e.Flags)
		offset += DamageProtocol.ENTRY
	end
	return b
end

-- Her kayıt için callback(typeIndex, x, y, z, damage, flags). Bozuk paket sessizce atlanır.
function DamageProtocol.Decode(
	b: buffer,
	callback: (
		typeIndex: number,
		x: number,
		y: number,
		z: number,
		damage: number,
		flags: number
	) -> ()
)
	local length = buffer.len(b)
	if length < DamageProtocol.HEADER then
		return
	end
	local count = buffer.readu8(b, 0)
	if length < DamageProtocol.HEADER + DamageProtocol.ENTRY * count then
		return
	end
	local offset = DamageProtocol.HEADER
	for _ = 1, count do
		callback(
			buffer.readu16(b, offset),
			dequantize(buffer.readi16(b, offset + 2)),
			dequantize(buffer.readi16(b, offset + 4)),
			dequantize(buffer.readi16(b, offset + 6)),
			buffer.readu32(b, offset + 8),
			buffer.readu8(b, offset + 12)
		)
		offset += DamageProtocol.ENTRY
	end
end

return DamageProtocol
