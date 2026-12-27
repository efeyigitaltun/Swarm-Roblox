--!strict
-- Mermi ve efekt görsellerinin ağ formatı. Mermi sunucuda simüle edilir; istemci sadece çizer.
-- Bir tick'teki tüm kayıtlar tek bir buffer'da, güvenilir RemoteEvent (ProjectileEvents) ile gider.
--
-- Kayıtlar (little-endian):
--   SPAWN  u8 1, u16 id, u8 visual, i16 x, i16 y, i16 z, i16 dirX, i16 dirZ, u16 speed*10, u16 range*10  (18 bayt)
--   END    u8 2, u16 id                                                                                  (3 bayt)
--   EFFECT u8 3, u8 effect, i16 x, i16 y, i16 z, u16 radius*10, u8 yaw                                   (11 bayt)
--   (yaw: modelin önünün baktığı yön, 256 adım; 0 = yön yok (-Z))
--   MOVING u8 9, EFFECT ile aynı 10 bayt, i16 velX*100, i16 velZ*100, u8 duration*50, u8 track            (17 bayt)
--   (kendi hızıyla kayan efekt. track 0 değilse aynı efekt + track yeniden gelince istemci yeni parça çizmez,
--   eskisinin yolunu düzeltir)
--   LINE   u8 8, u8 effect, i16 x, i16 y, i16 z, i16 dirX, i16 dirZ, u16 halfWidth*10, u16 length*10      (16 bayt)
--   (başlangıç noktasından yön boyunca uzanan çizgi efekti)
--   TELEGRAPH u8 4, u8 shape, i16 x, i16 y, i16 z, i16 dirX, i16 dirZ, u16 length*10, u16 width*10,
--             u16 duration*100                                                                         (20 bayt)
--   (boss saldırı uyarısı; shape: 1 Circle, 2 Line, 3 Cone. Cone'da width = açı derecesi)
--   ATTACHED u8 5, u8 effect, f64 userId, i16 dx, i16 dy, i16 dz, u16 radius*10, u8 yaw                   (19 bayt)
--   (oyuncuya bağlı efekt: konum, sahibinin konumuna göre fark; istemci efekti ekranda kaldığı sürece
--   o oyuncunun karakterine göre çizer, böylece yürürken geride kalmaz)
--   ORBIT  u8 7, u8 effect, f64 userId, u16 radius*10, u16 angle*10000, i16 spin*1000, u8 count, u16 orbit*10,
--             u8 secondCount, u16 secondOrbit*10                                                       (22 bayt)
--   (oyuncunun çevresinde dönen görseller; istemci sürekli döndürür, kayıt sadece ayarları ve açıyı yeniler)
--   SOUND  u8 6, u8 sound, f64 userId                                                                    (10 bayt)
--   (silah sesi; sound = Config.Sounds.Sounds adlarının alfabetik sırası, userId = silahın sahibi)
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
ProjectileProtocol.TELEGRAPH = 4
ProjectileProtocol.ATTACHED = 5
ProjectileProtocol.SOUND = 6
ProjectileProtocol.ORBIT = 7
ProjectileProtocol.LINE = 8
ProjectileProtocol.MOVING = 9
ProjectileProtocol.SPAWN_SIZE = 18
ProjectileProtocol.END_SIZE = 3
ProjectileProtocol.EFFECT_SIZE = 11
ProjectileProtocol.TELEGRAPH_SIZE = 20
ProjectileProtocol.ATTACHED_SIZE = 19
ProjectileProtocol.SOUND_SIZE = 10
ProjectileProtocol.ORBIT_SIZE = 22
ProjectileProtocol.LINE_SIZE = 16
ProjectileProtocol.MOVING_SIZE = 17

-- Uyarı şekilleri (ağda numara olarak gider).
ProjectileProtocol.SHAPE_CIRCLE = 1
ProjectileProtocol.SHAPE_LINE = 2
ProjectileProtocol.SHAPE_CONE = 3
local SHAPE_INDEX: { [string]: number } = { Circle = 1, Line = 2, Cone = 3 }

function ProjectileProtocol.ShapeIndex(shape: string): number
	return SHAPE_INDEX[shape] or 1
end

local DIR_SCALE = 32767
local ANGLE_SCALE = 10000 -- 2 pi * 10000 < 65535
local YAW_STEPS = 256
local VELOCITY_SCALE = 100 -- en fazla ~327 stud/sn
local DURATION_SCALE = 50 -- en fazla 5,1 sn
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

-- Ses adı <-> numara: iki tarafta da aynı Config'ten alfabetik sıra (1'den başlar; 0 = bilinmeyen).
local soundNames: { string } = {}
local soundIndex: { [string]: number } = {}
for name in Config.Sounds.Sounds do
	table.insert(soundNames, name)
end
table.sort(soundNames)
for i, name in soundNames do
	soundIndex[name] = i
end

function ProjectileProtocol.SoundIndex(name: string): number
	return soundIndex[name] or 0
end

function ProjectileProtocol.SoundName(index: number): string?
	return soundNames[index]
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

-- XZ yönü -> yaw (rad): CFrame.Angles(0, yaw, 0) bu yöne bakar. Yön yoksa 0.
function ProjectileProtocol.Yaw(direction: Vector3?): number
	if direction == nil or (direction.X == 0 and direction.Z == 0) then
		return 0
	end
	return math.atan2(-direction.X, -direction.Z)
end

local function yawByte(yaw: number): number
	return math.round(yaw / (2 * math.pi) * YAW_STEPS) % YAW_STEPS
end

local function byteYaw(value: number): number
	return value / YAW_STEPS * 2 * math.pi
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
	radius: number,
	yaw: number
): number
	buffer.writeu8(b, offset, ProjectileProtocol.EFFECT)
	buffer.writeu8(b, offset + 1, effect)
	buffer.writei16(b, offset + 2, quantize(x))
	buffer.writei16(b, offset + 4, quantize(y))
	buffer.writei16(b, offset + 6, quantize(z))
	buffer.writeu16(b, offset + 8, clampU16(radius * 10))
	buffer.writeu8(b, offset + 10, yawByte(yaw))
	return offset + ProjectileProtocol.EFFECT_SIZE
end

function ProjectileProtocol.WriteMoving(
	b: buffer,
	offset: number,
	effect: number,
	x: number,
	y: number,
	z: number,
	radius: number,
	yaw: number,
	velX: number,
	velZ: number,
	duration: number,
	track: number
): number
	ProjectileProtocol.WriteEffect(b, offset, effect, x, y, z, radius, yaw)
	buffer.writeu8(b, offset, ProjectileProtocol.MOVING)
	buffer.writei16(b, offset + 11, math.clamp(math.round(velX * VELOCITY_SCALE), -32767, 32767))
	buffer.writei16(b, offset + 13, math.clamp(math.round(velZ * VELOCITY_SCALE), -32767, 32767))
	buffer.writeu8(b, offset + 15, math.clamp(math.round(duration * DURATION_SCALE), 1, 255))
	buffer.writeu8(b, offset + 16, math.clamp(track, 0, 255))
	return offset + ProjectileProtocol.MOVING_SIZE
end

function ProjectileProtocol.WriteLine(
	b: buffer,
	offset: number,
	effect: number,
	x: number,
	y: number,
	z: number,
	dirX: number,
	dirZ: number,
	halfWidth: number,
	length: number
): number
	buffer.writeu8(b, offset, ProjectileProtocol.LINE)
	buffer.writeu8(b, offset + 1, effect)
	buffer.writei16(b, offset + 2, quantize(x))
	buffer.writei16(b, offset + 4, quantize(y))
	buffer.writei16(b, offset + 6, quantize(z))
	buffer.writei16(b, offset + 8, math.round(math.clamp(dirX, -1, 1) * DIR_SCALE))
	buffer.writei16(b, offset + 10, math.round(math.clamp(dirZ, -1, 1) * DIR_SCALE))
	buffer.writeu16(b, offset + 12, clampU16(halfWidth * 10))
	buffer.writeu16(b, offset + 14, clampU16(length * 10))
	return offset + ProjectileProtocol.LINE_SIZE
end

function ProjectileProtocol.WriteAttachedEffect(
	b: buffer,
	offset: number,
	effect: number,
	userId: number,
	dx: number,
	dy: number,
	dz: number,
	radius: number,
	yaw: number
): number
	buffer.writeu8(b, offset, ProjectileProtocol.ATTACHED)
	buffer.writeu8(b, offset + 1, effect)
	buffer.writef64(b, offset + 2, userId)
	buffer.writei16(b, offset + 10, quantize(dx))
	buffer.writei16(b, offset + 12, quantize(dy))
	buffer.writei16(b, offset + 14, quantize(dz))
	buffer.writeu16(b, offset + 16, clampU16(radius * 10))
	buffer.writeu8(b, offset + 18, yawByte(yaw))
	return offset + ProjectileProtocol.ATTACHED_SIZE
end

function ProjectileProtocol.WriteOrbit(
	b: buffer,
	offset: number,
	effect: number,
	userId: number,
	radius: number,
	angle: number,
	spin: number,
	count: number,
	orbit: number,
	secondCount: number,
	secondOrbit: number
): number
	buffer.writeu8(b, offset, ProjectileProtocol.ORBIT)
	buffer.writeu8(b, offset + 1, effect)
	buffer.writef64(b, offset + 2, userId)
	buffer.writeu16(b, offset + 10, clampU16(radius * 10))
	buffer.writeu16(b, offset + 12, clampU16(angle % (2 * math.pi) * ANGLE_SCALE))
	buffer.writei16(b, offset + 14, math.clamp(math.round(spin * 1000), -32767, 32767))
	buffer.writeu8(b, offset + 16, math.clamp(count, 0, 255))
	buffer.writeu16(b, offset + 17, clampU16(orbit * 10))
	buffer.writeu8(b, offset + 19, math.clamp(secondCount, 0, 255))
	buffer.writeu16(b, offset + 20, clampU16(secondOrbit * 10))
	return offset + ProjectileProtocol.ORBIT_SIZE
end

function ProjectileProtocol.WriteSound(b: buffer, offset: number, sound: number, userId: number): number
	buffer.writeu8(b, offset, ProjectileProtocol.SOUND)
	buffer.writeu8(b, offset + 1, sound)
	buffer.writef64(b, offset + 2, userId)
	return offset + ProjectileProtocol.SOUND_SIZE
end

function ProjectileProtocol.WriteTelegraph(
	b: buffer,
	offset: number,
	shape: number,
	x: number,
	y: number,
	z: number,
	dirX: number,
	dirZ: number,
	length: number,
	width: number,
	duration: number
): number
	buffer.writeu8(b, offset, ProjectileProtocol.TELEGRAPH)
	buffer.writeu8(b, offset + 1, shape)
	buffer.writei16(b, offset + 2, quantize(x))
	buffer.writei16(b, offset + 4, quantize(y))
	buffer.writei16(b, offset + 6, quantize(z))
	buffer.writei16(b, offset + 8, math.round(math.clamp(dirX, -1, 1) * DIR_SCALE))
	buffer.writei16(b, offset + 10, math.round(math.clamp(dirZ, -1, 1) * DIR_SCALE))
	buffer.writeu16(b, offset + 12, clampU16(length * 10))
	buffer.writeu16(b, offset + 14, clampU16(width * 10))
	buffer.writeu16(b, offset + 16, clampU16(duration * 100))
	-- 2 bayt yedek (ileride renk/sahip için), sıfır yazılır.
	buffer.writeu16(b, offset + 18, 0)
	return offset + ProjectileProtocol.TELEGRAPH_SIZE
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
	Effect: (effect: number, x: number, y: number, z: number, radius: number, yaw: number) -> (),
	Moving: (
		effect: number,
		x: number,
		y: number,
		z: number,
		radius: number,
		yaw: number,
		velX: number,
		velZ: number,
		duration: number,
		track: number
	) -> (),
	Line: (
		effect: number,
		x: number,
		y: number,
		z: number,
		dirX: number,
		dirZ: number,
		halfWidth: number,
		length: number
	) -> (),
	AttachedEffect: (
		effect: number,
		userId: number,
		dx: number,
		dy: number,
		dz: number,
		radius: number,
		yaw: number
	) -> (),
	Orbit: (
		effect: number,
		userId: number,
		radius: number,
		angle: number,
		spin: number,
		count: number,
		orbit: number,
		secondCount: number,
		secondOrbit: number
	) -> (),
	Telegraph: (
		shape: number,
		x: number,
		y: number,
		z: number,
		dirX: number,
		dirZ: number,
		length: number,
		width: number,
		duration: number
	) -> (),
	Sound: (sound: number, userId: number) -> (),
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
				buffer.readu16(b, offset + 8) / 10,
				byteYaw(buffer.readu8(b, offset + 10))
			)
			offset += ProjectileProtocol.EFFECT_SIZE
		elseif kind == ProjectileProtocol.MOVING then
			if offset + ProjectileProtocol.MOVING_SIZE > length then
				return false
			end
			handlers.Moving(
				buffer.readu8(b, offset + 1),
				dequantize(buffer.readi16(b, offset + 2)),
				dequantize(buffer.readi16(b, offset + 4)),
				dequantize(buffer.readi16(b, offset + 6)),
				buffer.readu16(b, offset + 8) / 10,
				byteYaw(buffer.readu8(b, offset + 10)),
				buffer.readi16(b, offset + 11) / VELOCITY_SCALE,
				buffer.readi16(b, offset + 13) / VELOCITY_SCALE,
				buffer.readu8(b, offset + 15) / DURATION_SCALE,
				buffer.readu8(b, offset + 16)
			)
			offset += ProjectileProtocol.MOVING_SIZE
		elseif kind == ProjectileProtocol.LINE then
			if offset + ProjectileProtocol.LINE_SIZE > length then
				return false
			end
			handlers.Line(
				buffer.readu8(b, offset + 1),
				dequantize(buffer.readi16(b, offset + 2)),
				dequantize(buffer.readi16(b, offset + 4)),
				dequantize(buffer.readi16(b, offset + 6)),
				buffer.readi16(b, offset + 8) / DIR_SCALE,
				buffer.readi16(b, offset + 10) / DIR_SCALE,
				buffer.readu16(b, offset + 12) / 10,
				buffer.readu16(b, offset + 14) / 10
			)
			offset += ProjectileProtocol.LINE_SIZE
		elseif kind == ProjectileProtocol.ATTACHED then
			if offset + ProjectileProtocol.ATTACHED_SIZE > length then
				return false
			end
			handlers.AttachedEffect(
				buffer.readu8(b, offset + 1),
				buffer.readf64(b, offset + 2),
				dequantize(buffer.readi16(b, offset + 10)),
				dequantize(buffer.readi16(b, offset + 12)),
				dequantize(buffer.readi16(b, offset + 14)),
				buffer.readu16(b, offset + 16) / 10,
				byteYaw(buffer.readu8(b, offset + 18))
			)
			offset += ProjectileProtocol.ATTACHED_SIZE
		elseif kind == ProjectileProtocol.TELEGRAPH then
			if offset + ProjectileProtocol.TELEGRAPH_SIZE > length then
				return false
			end
			handlers.Telegraph(
				buffer.readu8(b, offset + 1),
				dequantize(buffer.readi16(b, offset + 2)),
				dequantize(buffer.readi16(b, offset + 4)),
				dequantize(buffer.readi16(b, offset + 6)),
				buffer.readi16(b, offset + 8) / DIR_SCALE,
				buffer.readi16(b, offset + 10) / DIR_SCALE,
				buffer.readu16(b, offset + 12) / 10,
				buffer.readu16(b, offset + 14) / 10,
				buffer.readu16(b, offset + 16) / 100
			)
			offset += ProjectileProtocol.TELEGRAPH_SIZE
		elseif kind == ProjectileProtocol.SOUND then
			if offset + ProjectileProtocol.SOUND_SIZE > length then
				return false
			end
			handlers.Sound(buffer.readu8(b, offset + 1), buffer.readf64(b, offset + 2))
			offset += ProjectileProtocol.SOUND_SIZE
		elseif kind == ProjectileProtocol.ORBIT then
			if offset + ProjectileProtocol.ORBIT_SIZE > length then
				return false
			end
			handlers.Orbit(
				buffer.readu8(b, offset + 1),
				buffer.readf64(b, offset + 2),
				buffer.readu16(b, offset + 10) / 10,
				buffer.readu16(b, offset + 12) / ANGLE_SCALE,
				buffer.readi16(b, offset + 14) / 1000,
				buffer.readu8(b, offset + 16),
				buffer.readu16(b, offset + 17) / 10,
				buffer.readu8(b, offset + 19),
				buffer.readu16(b, offset + 20) / 10
			)
			offset += ProjectileProtocol.ORBIT_SIZE
		else
			return false
		end
	end
	return true
end

return ProjectileProtocol
