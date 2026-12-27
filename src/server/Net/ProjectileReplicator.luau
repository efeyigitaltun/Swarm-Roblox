--!strict
-- Sunucu -> istemci mermi/efekt görselleri. Tick boyunca kayıtlar tek bir çalışma buffer'ına yazılır,
-- Flush'ta tek paket olarak herkese (SetRecipients verildiyse sadece o oyunculara) gider. Paket doluysa tick ortasında erken gönderilir.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ProjectileProtocol = require(ReplicatedStorage.Shared.Net.ProjectileProtocol)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)

local CAPACITY = 4096 -- bayt; ~220 mermi doğumu

local ProjectileReplicator = {}

local work = buffer.create(CAPACITY)
local offset = 0
local bytesSent = 0
local warned: { [string]: boolean } = {}
local recipients: { Player }? = nil -- nil = herkes

local function send()
	if offset == 0 then
		return
	end
	local packet = buffer.create(offset)
	buffer.copy(packet, 0, work, 0, offset)
	local list = recipients
	if list then
		for _, player in list do
			Remotes.ProjectileEvents:FireClient(player, packet)
		end
	else
		Remotes.ProjectileEvents:FireAllClients(packet)
	end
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

-- Efekt. anchorPosition verilirse (oyuncuya bağlı efekt) sahibinin sunucudaki konumuna göre fark gönderilir.
-- Length verilirse Position'dan Direction boyunca uzanan çizgi olarak gider (çizgi oyuncuya bağlanamaz).
function ProjectileReplicator.OnEffect(spec: Types.EffectSpec, anchorPosition: Vector3?)
	local effect = ProjectileProtocol.EffectIndex(spec.EffectId)
	if effect == 0 then
		warnOnce("Efekt", spec.EffectId)
	end
	local position, radius, direction = spec.Position, spec.Radius, spec.Direction
	local length = spec.Length
	if length and direction then
		reserve(ProjectileProtocol.LINE_SIZE)
		offset = ProjectileProtocol.WriteLine(
			work,
			offset,
			effect,
			position.X,
			position.Y,
			position.Z,
			direction.X,
			direction.Z,
			radius,
			length
		)
		return
	end
	local yaw = ProjectileProtocol.Yaw(direction)
	local anchor = spec.Anchor
	if anchor and anchorPosition then
		local d = position - anchorPosition
		reserve(ProjectileProtocol.ATTACHED_SIZE)
		offset = ProjectileProtocol.WriteAttachedEffect(work, offset, effect, anchor.UserId, d.X, d.Y, d.Z, radius, yaw)
		return
	end
	local velocity = spec.Velocity
	if velocity then
		reserve(ProjectileProtocol.MOVING_SIZE)
		offset = ProjectileProtocol.WriteMoving(
			work,
			offset,
			effect,
			position.X,
			position.Y,
			position.Z,
			radius,
			yaw,
			velocity.X,
			velocity.Z,
			spec.Duration or 0.35,
			spec.Track or 0
		)
		return
	end
	reserve(ProjectileProtocol.EFFECT_SIZE)
	offset = ProjectileProtocol.WriteEffect(work, offset, effect, position.X, position.Y, position.Z, radius, yaw)
end

function ProjectileReplicator.OnOrbit(spec: Types.OrbitSpec)
	local effect = ProjectileProtocol.EffectIndex(spec.EffectId)
	if effect == 0 then
		warnOnce("Efekt", spec.EffectId)
	end
	reserve(ProjectileProtocol.ORBIT_SIZE)
	offset = ProjectileProtocol.WriteOrbit(
		work,
		offset,
		effect,
		spec.Owner.UserId,
		spec.Radius,
		spec.Angle,
		spec.Spin,
		spec.Count,
		spec.OrbitRadius,
		spec.SecondCount,
		spec.SecondOrbitRadius
	)
end

function ProjectileReplicator.OnTelegraph(
	shape: string,
	position: Vector3,
	direction: Vector3,
	length: number,
	width: number,
	duration: number
)
	reserve(ProjectileProtocol.TELEGRAPH_SIZE)
	offset = ProjectileProtocol.WriteTelegraph(
		work,
		offset,
		ProjectileProtocol.ShapeIndex(shape),
		position.X,
		position.Y,
		position.Z,
		direction.X,
		direction.Z,
		length,
		width,
		duration
	)
end

-- Silah sesi (Config.Sounds.Sounds adı); istemci sahibine göre ses yüksekliğini seçer.
function ProjectileReplicator.OnSound(name: string, userId: number)
	local sound = ProjectileProtocol.SoundIndex(name)
	if sound == 0 then
		if not warned["Ses" .. name] then
			warned["Ses" .. name] = true
			warn(`[Projectile] Ses "{name}" Config.Sounds listesinde yok; çalınmayacak`)
		end
		return
	end
	reserve(ProjectileProtocol.SOUND_SIZE)
	offset = ProjectileProtocol.WriteSound(work, offset, sound, userId)
end

-- Lobideki antrenman alanı: görseller sadece alandaki oyunculara gider (tablo saklanır, çağıran günceller).
-- nil = herkes (run). Birikmiş kayıtlar önce eski alıcılara gönderilir.
function ProjectileReplicator.SetRecipients(players: { Player }?)
	send()
	recipients = players
end

function ProjectileReplicator.Flush()
	send()
end

-- Son çağrıdan beri bir oyuncuya gönderilen ham bayt.
function ProjectileReplicator.TakeBytesSent(): number
	local value = bytesSent
	bytesSent = 0
	return value
end

return ProjectileReplicator
