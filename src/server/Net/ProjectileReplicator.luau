--!strict
-- Sunucu -> istemci mermi/efekt görselleri. Tick boyunca kayıtlar tek bir çalışma buffer'ına yazılır,
-- Flush'ta tek paket olarak herkese gider. Paket doluysa tick ortasında erken gönderilir.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ProjectileProtocol = require(ReplicatedStorage.Shared.Net.ProjectileProtocol)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)

local CAPACITY = 4096 -- bayt; ~220 mermi doğumu
-- İsabet VFX kayıtları (F1-6) tick başına sınırlı: ağ bütçesi (oyuncu başına < 50 KB/sn) aşılmasın.
-- 15 Hz'de en kötü durum ~(32 + 32) * 9 B * 15 = ~8.6 KB/sn. Sadece görsel; sınırı aşan vuruş çizilmez.
local MAX_HITS_PER_TICK = 32
local MAX_KILLS_PER_TICK = 32

local ProjectileReplicator = {}

local work = buffer.create(CAPACITY)
local offset = 0
local bytesSent = 0
local warned: { [string]: boolean } = {}
local hitsThisTick = 0
local killsThisTick = 0

local function send()
	if offset == 0 then
		return
	end
	local packet = buffer.create(offset)
	buffer.copy(packet, 0, work, 0, offset)
	Remotes.ProjectileEvents:FireAllClients(packet)
	bytesSent += offset
	offset = 0
end

local function reserve(size: number)
	if offset + size > CAPACITY then
		send()
	end
end

local function warnOnce(kind: string, name: string)
	local key = kind .. name
	if not warned[key] then
		warned[key] = true
		warn(`[Projectile] {kind} "{name}" Config.Visuals listesinde yok; istemci varsayılan görseli çizecek`)
	end
end

function ProjectileReplicator.OnSpawn(
	id: number,
	visualId: string,
	origin: Vector3,
	dirX: number,
	dirZ: number,
	speed: number,
	range: number
)
	local visual = ProjectileProtocol.ProjectileIndex(visualId)
	if visual == 0 then
		warnOnce("Mermi görseli", visualId)
	end
	reserve(ProjectileProtocol.SPAWN_SIZE)
	offset =
		ProjectileProtocol.WriteSpawn(work, offset, id, visual, origin.X, origin.Y, origin.Z, dirX, dirZ, speed, range)
end

function ProjectileReplicator.OnEnd(id: number)
	reserve(ProjectileProtocol.END_SIZE)
	offset = ProjectileProtocol.WriteEnd(work, offset, id)
end

function ProjectileReplicator.OnEffect(effectId: string, position: Vector3, radius: number)
	local effect = ProjectileProtocol.EffectIndex(effectId)
	if effect == 0 then
		warnOnce("Efekt", effectId)
	end
	reserve(ProjectileProtocol.EFFECT_SIZE)
	offset = ProjectileProtocol.WriteEffect(work, offset, effect, position.X, position.Y, position.Z, radius)
end

-- Mob vuruldu (isabet VFX'i). crit/killed bayrakları; konum mobun sunucudaki konumu.
function ProjectileReplicator.OnHit(position: Vector3, radius: number, crit: boolean, killed: boolean)
	if killed then
		if killsThisTick >= MAX_KILLS_PER_TICK then
			return
		end
		killsThisTick += 1
	else
		if hitsThisTick >= MAX_HITS_PER_TICK then
			return
		end
		hitsThisTick += 1
	end
	local flags = (if crit then ProjectileProtocol.HIT_CRIT else 0)
		+ (if killed then ProjectileProtocol.HIT_KILL else 0)
	reserve(ProjectileProtocol.HIT_SIZE)
	offset = ProjectileProtocol.WriteHit(work, offset, flags, position.X, position.Y, position.Z, radius)
end

function ProjectileReplicator.Flush()
	send()
	hitsThisTick = 0
	killsThisTick = 0
end

-- Son çağrıdan beri bir oyuncuya gönderilen ham bayt.
function ProjectileReplicator.TakeBytesSent(): number
	local value = bytesSent
	bytesSent = 0
	return value
end

return ProjectileReplicator
