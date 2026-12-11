--!strict
-- Temel isabet VFX'i (F1-6, Kişi 3). Sadece görsel: sunucu HIT kaydı gönderir (ProjectileProtocol),
-- ProjectileRenderer bu modüle iletir. İstemci hiçbir şey göndermez.
--
--   * Vuruş: mobun üstünde kısa, açık camgöbeği bir parlama + birkaç kıvılcım.
--   * Kritik: daha büyük, beyaz parlama ve daha çok kıvılcım.
--   * Ölüm: camgöbeği halka parlaması + koyu duman patlaması (boyut mobun Hitbox'ına göre).
--   Renkler docs/art-style.md: camgöbeği = oyuncu tarafı (oyuncunun vuruşu), kırmızı tehlikeye ayrılmış.
--
-- Bütçe: tüm parçalar Init'te havuza alınır; oyun sırasında Instance yaratılmaz. Toplam 2
-- ParticleEmitter var (Rate 0, sadece :Emit), her olayda emitter'ın Attachment'ı olay noktasına taşınır.
-- Karede işlenen olay ve yayılan parçacık sayısı sınırlıdır.
local RunService = game:GetService("RunService")

local HitVfxRenderer = {
	Name = "HitVfxRenderer",
}

local CRIT = 1
local KILL = 2

-- Görsel sabitler (denge değil).
local PARK = CFrame.new(0, 5200, 0)
local ROOT_HEIGHT = 3 -- sunucudaki Y oyuncu kök parçası yüksekliği; zemine indir
local CENTER_FACTOR = 0.9 -- parlama zeminden Hitbox yarıçapının bu katı kadar yukarıda
local FLASH_POOL_SIZE = 24
local QUEUE_SIZE = 64 -- karede en fazla işlenen olay; fazlası atlanır
local MAX_PARTICLES_PER_FRAME = 48

local HIT_COLOR = Color3.fromRGB(190, 246, 248) -- açık camgöbeği
local CRIT_COLOR = Color3.fromRGB(255, 255, 255)
local KILL_COLOR = Color3.fromRGB(63, 216, 224) -- Ruh Camgöbeği
local SMOKE_COLOR = Color3.fromRGB(43, 48, 56) -- Çatı Kayrağı

-- Tür başına: süre (sn), başlangıç ve bitiş çapı (Hitbox yarıçapının katı), kıvılcım, duman.
type Style = { Duration: number, From: number, To: number, Color: Color3, Sparks: number, Smoke: number }
local HIT: Style = { Duration = 0.12, From = 0.5, To = 1.0, Color = HIT_COLOR, Sparks = 2, Smoke = 0 }
local CRIT_HIT: Style = { Duration = 0.18, From = 0.8, To = 1.6, Color = CRIT_COLOR, Sparks = 6, Smoke = 0 }
local DEATH: Style = { Duration = 0.25, From = 0.6, To = 2.2, Color = KILL_COLOR, Sparks = 4, Smoke = 5 }

type Flash = {
	Part: BasePart,
	Active: boolean,
	Start: number,
	Duration: number,
	From: number,
	To: number,
	CFrame: CFrame,
}

local flashes: { Flash } = {}
local nextFlash = 1
local active: { Flash } = {}
local activeCount = 0

-- Gelen olaylar (sıcak yolda tablo yaratmamak için paralel diziler).
local qFlags: { number } = table.create(QUEUE_SIZE, 0)
local qX: { number } = table.create(QUEUE_SIZE, 0)
local qY: { number } = table.create(QUEUE_SIZE, 0)
local qZ: { number } = table.create(QUEUE_SIZE, 0)
local qRadius: { number } = table.create(QUEUE_SIZE, 0)
local queued = 0

local moveParts: { BasePart } = {}
local moveCFrames: { CFrame } = {}
local lastMoveCount = 0

local sparkAttachment: Attachment
local sparks: ParticleEmitter
local smokeAttachment: Attachment
local smoke: ParticleEmitter

local stats = { Hits = 0, Dropped = 0 }

-- Havuz (sadece Init) ----------------------------------------------------------------------
local function quiet(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
end

local function makeEmitter(host: BasePart, name: string): (Attachment, ParticleEmitter)
	local attachment = Instance.new("Attachment")
	attachment.Name = name
	attachment.Parent = host
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Rate = 0 -- sadece :Emit ile
	emitter.LockedToPart = false
	emitter.Parent = attachment
	return attachment, emitter
end

local function build(folder: Folder)
	for i = 1, FLASH_POOL_SIZE do
		local part = Instance.new("Part")
		part.Name = `Flash_{i}`
		part.Shape = Enum.PartType.Ball
		part.Material = Enum.Material.Neon
		part.Size = Vector3.one
		part.Transparency = 1
		part.CFrame = PARK
		quiet(part)
		part.Parent = folder
		flashes[i] = {
			Part = part,
			Active = false,
			Start = 0,
			Duration = 0,
			From = 0,
			To = 0,
			CFrame = PARK,
		}
	end

	local host = Instance.new("Part")
	host.Name = "EmitterHost"
	host.Size = Vector3.one * 0.2
	host.Transparency = 1
	host.CFrame = CFrame.identity
	quiet(host)
	host.Parent = folder

	sparkAttachment, sparks = makeEmitter(host, "HitSparks")
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Color = ColorSequence.new(CRIT_COLOR, KILL_COLOR)
	sparks.LightEmission = 1
	sparks.Lifetime = NumberRange.new(0.15, 0.3)
	sparks.Speed = NumberRange.new(10, 18)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Drag = 6
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.Transparency = NumberSequence.new(0, 0.3)

	smokeAttachment, smoke = makeEmitter(host, "DeathSmoke")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(SMOKE_COLOR)
	smoke.LightEmission = 0
	smoke.Lifetime = NumberRange.new(0.35, 0.55)
	smoke.Speed = NumberRange.new(4, 8)
	smoke.SpreadAngle = Vector2.new(180, 180)
	smoke.Drag = 4
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.2),
		NumberSequenceKeypoint.new(1, 2.4),
	})
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
end

-- Olaylar -----------------------------------------------------------------------------------
-- ProjectileRenderer HIT kaydı geldikçe çağırır. Kare sonunda toplu işlenir.
function HitVfxRenderer.Hit(flags: number, x: number, y: number, z: number, radius: number)
	stats.Hits += 1
	if queued >= QUEUE_SIZE then
		stats.Dropped += 1
		return
	end
	queued += 1
	qFlags[queued], qX[queued], qY[queued], qZ[queued], qRadius[queued] = flags, x, y, z, radius
end

local function startFlash(style: Style, position: Vector3, radius: number, now: number)
	-- Halka havuz: en eski parlama yeniden kullanılır (havuz doluysa kısa kesilir).
	local flash = flashes[nextFlash]
	nextFlash = nextFlash % FLASH_POOL_SIZE + 1
	if not flash.Active then
		flash.Active = true
		activeCount += 1
		active[activeCount] = flash
	end
	flash.Start = now
	flash.Duration = style.Duration
	flash.From = style.From * radius * 2
	flash.To = style.To * radius * 2
	flash.CFrame = CFrame.new(position)
	flash.Part.Color = style.Color
end

local function processQueue(now: number)
	local budget = MAX_PARTICLES_PER_FRAME
	for i = 1, queued do
		local flags, radius = qFlags[i], math.max(qRadius[i], 0.5)
		local killed = bit32.btest(flags, KILL)
		local style = if killed then DEATH elseif bit32.btest(flags, CRIT) then CRIT_HIT else HIT
		local position = Vector3.new(qX[i], qY[i] - ROOT_HEIGHT + radius * CENTER_FACTOR, qZ[i])
		startFlash(style, position, radius, now)

		local scale = math.clamp(radius / 1.5, 1, 3) -- bosslarda daha çok parçacık
		local sparkCount = math.min(math.round(style.Sparks * scale), budget)
		if sparkCount > 0 then
			sparkAttachment.WorldPosition = position
			sparks:Emit(sparkCount)
			budget -= sparkCount
		end
		local smokeCount = math.min(math.round(style.Smoke * scale), budget)
		if smokeCount > 0 then
			smokeAttachment.WorldPosition = position
			smoke:Emit(smokeCount)
			budget -= smokeCount
		end
	end
	queued = 0
end

-- Kare döngüsü --------------------------------------------------------------------------
local function render()
	local now = os.clock()
	if queued > 0 then
		processQueue(now)
	end

	local n = 0
	local i = activeCount
	while i >= 1 do
		local flash = active[i]
		local alpha = (now - flash.Start) / flash.Duration
		local part = flash.Part
		if alpha >= 1 then
			-- swap-remove ve park et
			flash.Active = false
			active[i] = active[activeCount]
			active[activeCount] = nil
			activeCount -= 1
			part.Transparency = 1
			n += 1
			moveParts[n] = part
			moveCFrames[n] = PARK
		else
			-- Sadece birkaç aktif parlamada özellik yazılır.
			local eased = 1 - (1 - alpha) * (1 - alpha)
			part.Size = Vector3.one * (flash.From + (flash.To - flash.From) * eased)
			part.Transparency = 0.15 + 0.85 * alpha
			n += 1
			moveParts[n] = part
			moveCFrames[n] = flash.CFrame
		end
		i -= 1
	end

	for k = n + 1, lastMoveCount do
		moveParts[k] = nil
		moveCFrames[k] = nil
	end
	lastMoveCount = n
	if n > 0 then
		workspace:BulkMoveTo(moveParts, moveCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- Herkese açık API -------------------------------------------------------------------------

-- Son çağrıdan beri gelen ve kuyruk dolu olduğu için atlanan vuruşlar; sayaçları sıfırlar.
function HitVfxRenderer.TakeStats(_self: typeof(HitVfxRenderer))
	local copy = { Hits = stats.Hits, Dropped = stats.Dropped, Active = activeCount }
	stats.Hits, stats.Dropped = 0, 0
	return copy
end

function HitVfxRenderer:Init()
	local folder = Instance.new("Folder")
	folder.Name = "HitVfx"
	build(folder)
	folder.Parent = workspace
end

function HitVfxRenderer:Start()
	-- MicroProfiler'da "Swarm.HitVfxRenderer" olarak görünür.
	RunService.PreRender:Connect(function()
		debug.profilebegin("Swarm.HitVfxRenderer")
		render()
		debug.profileend()
	end)
end

return HitVfxRenderer
