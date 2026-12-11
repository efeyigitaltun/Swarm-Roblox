--!strict
-- Mermi ve efekt görsellerinin ağ formatı. Mermi sunucuda simüle edilir; istemci sadece çizer.
-- Bir tick'teki tüm kayıtlar tek bir buffer'da, güvenilir RemoteEvent (ProjectileEvents) ile gider.
--
-- Kayıtlar (little-endian):
--   SPAWN  u8 1, u16 id, u8 visual, i16 x, i16 y, i16 z, i16 dirX, i16 dirZ, u16 speed*10, u16 range*10  (18 bayt)
--   END    u8 2, u16 id                                                                                  (3 bayt)
--   EFFECT u8 3, u8 effect, i16 x, i16 y, i16 z, u16 radius*10                                           (10 bayt)
--   HIT    u8 4, u8 flags, i16 x, i16 y, i16 z, u8 radius*10                                              (9 bayt)
--          flags: 1 = kritik, 2 = mob bu vuruşla öldü. Sadece isabet VFX'i için (F1-6, Kişi 3).
-- Konum MobProtocol ile aynı ölçekte (1/8 stud). Görsel/efekt numarası Config.Visuals listesindeki sıradır.
-- Menzil sonuna gelen mermi için END gönderilmez: istemci aynı menzili kendisi bilir.
-- END sadece mermi menzilden önce biterse (delme hakkı dolunca) gider.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local MobProtocol = require(ReplicatedStorage.Shared.Net.MobProtocol)

local ProjectileProtocol = {}

ProjectileProtocol.SPAWN = 1
ProjectileProtocol.END = 2
ProjectileProtocol.EFFECT = 3
ProjectileProtocol.HIT = 4
ProjectileProtocol.SPAWN_SIZE = 18
ProjectileProtocol.END_SIZE = 3
ProjectileProtocol.EFFECT_SIZE = 10
ProjectileProtocol.HIT_SIZE = 9
ProjectileProtocol.HIT_CRIT = 1
ProjectileProtocol.HIT_KILL = 2

local DIR_SCALE = 32767
local quantize = MobProtocol.Quantize
local dequantize = MobProtocol.Dequantize

-- Ad <-> numara (1'den başlar; 0 = bilinmeyen, istemci varsayılan görseli çizer)
local projectileIndex: { [string]: number } = {}
local effectIndex: { [string]: number } = {}
for i, name in Config.Visuals.Projectiles do
	projectileIndex[name] = i
end
for i, name in Config.Visuals.Effects do
	effectIndex[name] = i
end

function ProjectileProtocol.ProjectileIndex(name: string): number
	return projectileIndex[name] or 0
end

function ProjectileProtocol.EffectIndex(name: string): number
	return effectIndex[name] or 0
end

function ProjectileProtocol.ProjectileName(index: number): string?
	return Config.Visuals.Projectiles[index]
end

function ProjectileProtocol.EffectName(index: number): string?
	return Config.Visuals.Effects[index]
end

local function clampU16(value: number): number
	return math.clamp(math.round(value), 0, 65535)
end

-- Yazıcılar: verilen offset'e yazar, yeni offset'i döner. Buffer'da yer olduğundan çağıran emin olur.
function ProjectileProtocol.WriteSpawn(
	b: buffer,
	offset: number,
	id: number,
	visual: number,
	x: number,
	y: number,
	z: number,
	dirX: number,
	dirZ: number,
	speed: number,
	range: number
): number
	buffer.writeu8(b, offset, ProjectileProtocol.SPAWN)
	buffer.writeu16(b, offset + 1, id)
	buffer.writeu8(b, offset + 3, visual)
	buffer.writei16(b, offset + 4, quantize(x))
	buffer.writei16(b, offset + 6, quantize(y))
	buffer.writei16(b, offset + 8, quantize(z))
	buffer.writei16(b, offset + 10, math.round(math.clamp(dirX, -1, 1) * DIR_SCALE))
	buffer.writei16(b, offset + 12, math.round(math.clamp(dirZ, -1, 1) * DIR_SCALE))
	buffer.writeu16(b, offset + 14, clampU16(speed * 10))
	buffer.writeu16(b, offset + 16, clampU16(range * 10))
	return offset + ProjectileProtocol.SPAWN_SIZE
end

function ProjectileProtocol.WriteEnd(b: buffer, offset: number, id: number): number
	buffer.writeu8(b, offset, ProjectileProtocol.END)
	buffer.writeu16(b, offset + 1, id)
	return offset + ProjectileProtocol.END_SIZE
end

function ProjectileProtocol.WriteEffect(
	b: buffer,
	offset: number,
	effect: number,
	x: number,
	y: number,
	z: number,
	radius: number
): number
	buffer.writeu8(b, offset, ProjectileProtocol.EFFECT)
	buffer.writeu8(b, offset + 1, effect)
	buffer.writei16(b, offset + 2, quantize(x))
	buffer.writei16(b, offset + 4, quantize(y))
	buffer.writei16(b, offset + 6, quantize(z))
	buffer.writeu16(b, offset + 8, clampU16(radius * 10))
	return offset + ProjectileProtocol.EFFECT_SIZE
end

function ProjectileProtocol.WriteHit(
	b: buffer,
	offset: number,
	flags: number,
	x: number,
	y: number,
	z: number,
	radius: number
): number
	buffer.writeu8(b, offset, ProjectileProtocol.HIT)
	buffer.writeu8(b, offset + 1, flags)
	buffer.writei16(b, offset + 2, quantize(x))
	buffer.writei16(b, offset + 4, quantize(y))
	buffer.writei16(b, offset + 6, quantize(z))
	buffer.writeu8(b, offset + 8, math.clamp(math.round(radius * 10), 0, 255))
	return offset + ProjectileProtocol.HIT_SIZE
end

export type Handlers = {
	Spawn: (
		id: number,
		visual: number,
		x: number,
		y: number,
		z: number,
		dirX: number,
		dirZ: number,
		speed: number,
		range: number
	) -> (),
	End: (id: number) -> (),
	Effect: (effect: number, x: number, y: number, z: number, radius: number) -> (),
	Hit: (flags: number, x: number, y: number, z: number, radius: number) -> (),
}

-- Paketi çözer. Bozuk/bilinmeyen kayıtta durur ve false döner (hata fırlatmaz).
function ProjectileProtocol.Decode(b: buffer, handlers: Handlers): boolean
	local length = buffer.len(b)
	local offset = 0
	while offset < length do
		local kind = buffer.readu8(b, offset)
		if kind == ProjectileProtocol.SPAWN then
			if offset + ProjectileProtocol.SPAWN_SIZE > length then
				return false
			end
			handlers.Spawn(
				buffer.readu16(b, offset + 1),
				buffer.readu8(b, offset + 3),
				dequantize(buffer.readi16(b, offset + 4)),
				dequantize(buffer.readi16(b, offset + 6)),
				dequantize(buffer.readi16(b, offset + 8)),
				buffer.readi16(b, offset + 10) / DIR_SCALE,
				buffer.readi16(b, offset + 12) / DIR_SCALE,
				buffer.readu16(b, offset + 14) / 10,
				buffer.readu16(b, offset + 16) / 10
			)
			offset += ProjectileProtocol.SPAWN_SIZE
		elseif kind == ProjectileProtocol.END then
			if offset + ProjectileProtocol.END_SIZE > length then
				return false
			end
			handlers.End(buffer.readu16(b, offset + 1))
			offset += ProjectileProtocol.END_SIZE
		elseif kind == ProjectileProtocol.EFFECT then
			if offset + ProjectileProtocol.EFFECT_SIZE > length then
				return false
			end
			handlers.Effect(
				buffer.readu8(b, offset + 1),
				dequantize(buffer.readi16(b, offset + 2)),
				dequantize(buffer.readi16(b, offset + 4)),
				dequantize(buffer.readi16(b, offset + 6)),
				buffer.readu16(b, offset + 8) / 10
			)
			offset += ProjectileProtocol.EFFECT_SIZE
		elseif kind == ProjectileProtocol.HIT then
			if offset + ProjectileProtocol.HIT_SIZE > length then
				return false
			end
			handlers.Hit(
				buffer.readu8(b, offset + 1),
				dequantize(buffer.readi16(b, offset + 2)),
				dequantize(buffer.readi16(b, offset + 4)),
				dequantize(buffer.readi16(b, offset + 6)),
				buffer.readu8(b, offset + 8) / 10
			)
			offset += ProjectileProtocol.HIT_SIZE
		else
			return false
		end
	end
	return true
end

return ProjectileProtocol
