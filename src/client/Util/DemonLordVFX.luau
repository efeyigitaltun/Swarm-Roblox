--!strict
-- Demon Lord görsel efektleri (sadece istemci, hasar yok). Tema: kan. MobRenderer, sunucunun "BossAction"
-- niteliğiyle gelen her saldırıda ve faz değişiminde OnAction'ı çağırır.
--   * blood_wave: el kan buharıyla dolar; vuruşta önündeki koniye yayılan kan kesikleri ve damlalar.
--   * blood_spikes / blood_spikes_p2: uyarı halkalarının (TelegraphRenderer) bittiği yerde yerden kan dikenleri.
--   * summon: yere vuruşta kan halkası, şok dalgası ve çevresinde diken çemberi.
--   * counter (faz geçişi): bossun etrafında kan toplanır, sonra dev kan patlaması ve dikenler dalga olarak yayılır.
--   * tentacles: her vuruşta bossun çevresinde kan halkası ve kırbaç izleri.
--   * blood_dash: her atılmanın yolunda kan izi.
-- Zamanlar Config'teki saldırı değerlerinden (Telegraph, Hits, HitInterval, DashSpeed) gelir; BossRunner ile
-- aynı hesap. Parçalar, ışıklar ve yayıcılar Init'te havuza alınır; oyun sırasında Instance yaratılmaz
-- (el buharı model kopyası başına bir kez, ilk saldırıda kurulur).
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage.Shared.Types)
local ProjectileProtocol = require(ReplicatedStorage.Shared.Net.ProjectileProtocol)
local ModelTemplate = require(script.Parent.ModelTemplate)
local TelegraphRenderer = require(script.Parent.TelegraphRenderer)
local CrescentMoonVFX = require(script.Parent.CrescentMoonVFX)

type BossHandle = CrescentMoonVFX.BossHandle

local BLOOD = Color3.fromRGB(175, 0, 18)
local BRIGHT = Color3.fromRGB(255, 45, 45)
local DARK = Color3.fromRGB(45, 0, 6)
local DEEP = Color3.fromRGB(115, 0, 12) -- dikenlerin gölgeli yüzü
local PALE = Color3.fromRGB(255, 170, 160)

local PARK = CFrame.new(0, 5400, 0)
local FLAT = CFrame.Angles(0, 0, math.pi / 2) -- silindiri yere yatır

local RAY_UP = 6
local RAY_DOWN = 40
local FOLLOW_UP = 0.35 -- HitInterval yoksa (BossRunner ile aynı varsayılan)
local SPIKE_MATCH_WINDOW = 0.3 -- sn: saldırı ile uyarı halkası bu kadar arayla gelirse eşleşir
local SPIKES_PER_RING = 5
local MAX_LIGHT_RANGE = 24 -- ışık ekranı kırmızıya boğmasın
local MAX_BRIGHTNESS = 3
local SUMMON_SPIKES = 10
local COUNTER_SPIKES = 14

local POOL_SIZES: { [string]: number } = {
	Block = 40,
	Ball = 6,
	Cylinder = 12,
	Wedge = 120, -- diken = iki kama sırt sırta
}

type Pooled = {
	Part: BasePart,
	Kind: string,
	Light: PointLight?,
	Tweens: { Tween },
	Token: number,
}

local DemonLordVFX = {}

local folder: Folder? = nil
local free: { [string]: { Pooled } } = {}
local burstAnchor: BasePart
local burstLight: PointLight
local droplets: ParticleEmitter
local mist: ParticleEmitter
local chargeAnchor: BasePart
local chargeLight: PointLight
local chargeIn: ParticleEmitter
local handMists: { [Bone]: ParticleEmitter } = {}
-- Kan dikeni saldırısı: uyarı halkaları ile saldırının eşleşmesi (hangisi önce gelirse)
local spikeWaitUntil = 0
local spikeWaitRadius = 0
local recentRings: { { Time: number, Origin: Vector3, Radius: number, Duration: number } } = {}

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true
rayParams.IgnoreWater = true

local function groundAt(position: Vector3): Vector3
	local list: { Instance } = { folder :: Folder }
	local models = workspace:FindFirstChild("MobModels")
	if models then
		table.insert(list, models)
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(list, player.Character)
		end
	end
	rayParams.FilterDescendantsInstances = list
	local hit =
		workspace:Raycast(position + Vector3.new(0, RAY_UP, 0), Vector3.new(0, -(RAY_UP + RAY_DOWN), 0), rayParams)
	return if hit then hit.Position else position
end

local function quietPart(part: BasePart)
	ModelTemplate.QuietPart(part)
	part.Anchored = true
	part.CFrame = PARK
	part.Transparency = 1
end

local function newAnchor(name: string): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Size = Vector3.one
	quietPart(part)
	part.Parent = folder
	return part
end

local function newLight(parent: Instance): PointLight
	local light = Instance.new("PointLight")
	light.Color = BRIGHT
	light.Brightness = 0
	light.Shadows = false
	light.Parent = parent
	return light
end

local function newEmitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Rate = 0
	e.LightEmission = 0.6
	for key, value in props do
		(e :: any)[key] = value
	end
	e.Parent = parent
	return e
end

-- Havuz --------------------------------------------------------------------------------------
local function release(entry: Pooled)
	for _, t in entry.Tweens do
		t:Cancel()
	end
	table.clear(entry.Tweens)
	entry.Part.CFrame = PARK
	entry.Part.Transparency = 1
	if entry.Light then
		entry.Light.Brightness = 0
	end
	table.insert(free[entry.Kind], entry)
end

-- Havuzdan bir parça; `life` sn sonra kendiliğinden geri döner. Havuz boşsa nil (efekt eksik çizilir).
local function take(kind: string, life: number): Pooled?
	local entry = table.remove(free[kind])
	if entry == nil then
		return nil
	end
	entry.Token += 1
	local token = entry.Token
	task.delay(life, function()
		if entry.Token == token then
			release(entry)
		end
	end)
	return entry
end

local function tween(
	entry: Pooled | Instance,
	time: number,
	goal: { [string]: any },
	style: Enum.EasingStyle?,
	dir: Enum.EasingDirection?
)
	local info = TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out)
	if typeof(entry) == "Instance" then
		TweenService:Create(entry, info, goal):Play()
		return
	end
	local pooled = entry :: Pooled
	local t = TweenService:Create(pooled.Part, info, goal)
	table.insert(pooled.Tweens, t)
	t:Play()
end

local function place(
	kind: string,
	life: number,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	transparency: number,
	material: Enum.Material?
): Pooled?
	local entry = take(kind, life)
	if entry == nil then
		return nil
	end
	local part = entry.Part
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Transparency = transparency
	part.Material = material or Enum.Material.Neon
	return entry
end

local function forwardOf(boss: BossHandle): (Vector3?, Vector3)
	local pos, yaw = boss.Pose()
	if pos == nil or yaw == nil then
		return nil, Vector3.zAxis
	end
	return pos, Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
end

local function burst(position: Vector3, drops: number, mists: number, brightness: number, range: number)
	burstAnchor.CFrame = CFrame.new(position)
	if drops > 0 then
		droplets:Emit(drops)
	end
	if mists > 0 then
		mist:Emit(mists)
	end
	burstLight.Brightness = math.min(brightness, MAX_BRIGHTNESS)
	burstLight.Range = math.min(range, MAX_LIGHT_RANGE)
	tween(burstLight, 0.5, { Brightness = 0 })
end

-- Yerde genişleyen kan halkası (dış parlak, iç koyu gölmek).
local function bloodRing(ground: Vector3, radius: number, time: number)
	local base = CFrame.new(ground) * FLAT + Vector3.new(0, 0.2, 0)
	local ring = place("Cylinder", time + 0.2, Vector3.new(0.3, 2, 2), base, BRIGHT, 0.25)
	if ring then
		tween(ring, time, { Size = Vector3.new(0.05, radius * 2, radius * 2), Transparency = 1 })
	end
	local pool = place("Cylinder", time + 1.4, Vector3.new(0.12, 1, 1), base - Vector3.new(0, 0.05, 0), DARK, 0.3)
	if pool then
		pool.Part.Material = Enum.Material.SmoothPlastic
		tween(pool, time * 0.8, { Size = Vector3.new(0.12, math.min(radius, 12), math.min(radius, 12)) })
		task.delay(time + 0.3, function()
			tween(pool, 1, { Transparency = 1 })
		end)
	end
end

-- Kan dikeni: iki kama sırt sırta; yerin altından fırlar, bekler, geri gömülür.
local function spike(ground: Vector3, height: number, width: number, lean: Vector3, hold: number)
	local yaw = math.random() * math.pi * 2
	local tilt = CFrame.Angles(lean.X, 0, lean.Z)
	local half = Vector3.new(width * 0.5, height, width * 0.5)
	for side = 0, 1 do
		local offset = CFrame.Angles(0, yaw + side * math.pi, 0) * CFrame.new(0, 0, -width * 0.25)
		local up = CFrame.new(ground) * tilt * offset * CFrame.new(0, height / 2, 0)
		local down = up * CFrame.new(0, -height * 1.05, 0)
		local part = place("Wedge", hold + 0.9, half, down, if side == 0 then BLOOD else DEEP, 0)
		if part then
			part.Part.Material = Enum.Material.Neon
			tween(part, 0.12, { CFrame = up }, Enum.EasingStyle.Back)
			task.delay(0.12 + hold, function()
				tween(part, 0.5, { CFrame = down, Transparency = 0.6 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			end)
		end
	end
end

local function spikeCluster(center: Vector3, radius: number)
	local ground = groundAt(center)
	bloodRing(ground, radius, 0.35)
	burst(ground + Vector3.new(0, 0.5, 0), 25, 6, 4, radius * 2.5)
	spike(ground, radius * 1.1, radius * 0.28, Vector3.zero, 0.45)
	for i = 1, SPIKES_PER_RING - 1 do
		local a = (i / (SPIKES_PER_RING - 1)) * math.pi * 2 + math.random() * 0.6
		local r = radius * (0.45 + math.random() * 0.35)
		local p = ground + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		local lean = Vector3.new(math.sin(a) * 0.35, 0, -math.cos(a) * 0.35)
		task.delay(0.03 * i, function()
			spike(p, radius * (0.55 + math.random() * 0.3), radius * 0.18, lean, 0.35)
		end)
	end
end

-- Uyarı halkası çizildi: kan dikeni saldırısının halkasıysa süre bitince diken çıkar.
local function onTelegraph(shape: number, origin: Vector3, length: number, duration: number)
	if shape ~= ProjectileProtocol.SHAPE_CIRCLE then
		return
	end
	local now = os.clock()
	if now <= spikeWaitUntil and math.abs(length - spikeWaitRadius) < 0.01 then
		task.delay(duration, spikeCluster, origin, length)
		return
	end
	-- Saldırı haberi henüz gelmediyse kısa süre sakla.
	for i = #recentRings, 1, -1 do
		if now - recentRings[i].Time > SPIKE_MATCH_WINDOW then
			table.remove(recentRings, i)
		end
	end
	table.insert(recentRings, { Time = now, Origin = origin, Radius = length, Duration = duration })
end

local function bloodSpikes(attack: Types.BossAttack)
	local now = os.clock()
	local radius = attack.Width or 6
	spikeWaitUntil = now + SPIKE_MATCH_WINDOW
	spikeWaitRadius = radius
	for _, ring in recentRings do
		if now - ring.Time <= SPIKE_MATCH_WINDOW and math.abs(ring.Radius - radius) < 0.01 then
			task.delay(math.max(ring.Duration - (now - ring.Time), 0), spikeCluster, ring.Origin, ring.Radius)
		end
	end
	table.clear(recentRings)
end

-- Elde kan buharı (sağ el; model kopyası başına bir kez kurulur) -------------------------------
local function handMist(boss: BossHandle, duration: number)
	local hand = boss.Bone("RightHand")
	if hand == nil then
		return
	end
	local e = handMists[hand]
	if e == nil or e.Parent == nil then
		e = newEmitter(hand, {
			Color = ColorSequence.new(BRIGHT, DARK),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(0.3, 0.5),
			Speed = NumberRange.new(1, 3),
			SpreadAngle = Vector2.new(180, 180),
			Rate = 45,
			Enabled = false,
		})
		handMists[hand] = e
	end
	local emitter = e :: ParticleEmitter
	emitter.Enabled = true
	task.delay(duration, function()
		emitter.Enabled = false
	end)
end

-- blood_wave: koniye yayılan kan kesikleri --------------------------------------------------
local function bloodWave(boss: BossHandle, range: number, angle: number, strong: boolean)
	local pos, forward = forwardOf(boss)
	if pos == nil then
		return
	end
	local ground = groundAt(pos)
	local blades = if strong then 9 else 7
	local half = math.rad(angle) / 2
	for i = 1, blades do
		local a = -half + (i - 0.5) / blades * half * 2
		local dir = CFrame.Angles(0, a, 0):VectorToWorldSpace(forward)
		local height = if strong then 5 else 4
		local start = CFrame.lookAlong(ground + dir * 2 + Vector3.new(0, height / 2, 0), dir)
		local finish = CFrame.lookAlong(ground + dir * range + Vector3.new(0, height * 0.2, 0), dir)
		local blade = place("Block", 0.55, Vector3.new(1.2, height, 0.6), start, BRIGHT, 0.05)
		if blade then
			tween(blade, 0.4, {
				CFrame = finish,
				Size = Vector3.new(range * 2 * math.tan(half) / blades, height * 0.35, 2.2),
				Transparency = 1,
				Color = BLOOD,
			}, Enum.EasingStyle.Quart)
		end
	end
	local front = ground + forward * (range * 0.4) + Vector3.new(0, 1, 0)
	burst(front, 30, 8, 5, range)
end

-- summon / counter: yere vuruş, halka ve diken çemberi ---------------------------------------
local function groundSlam(boss: BossHandle, radius: number, spikes: number, ringFrom: number, ringTo: number)
	local pos = boss.Pose()
	if pos == nil then
		return
	end
	local ground = groundAt(pos)
	bloodRing(ground, radius, 0.6)
	burst(ground + Vector3.new(0, 1, 0), 45, 14, 7, radius * 1.6)
	local flash = place("Ball", 0.6, Vector3.one * 2, CFrame.new(ground + Vector3.new(0, 1.5, 0)), PALE, 0.45)
	if flash then
		flash.Part.Material = Enum.Material.ForceField
		tween(
			flash,
			0.45,
			{ Size = Vector3.one * math.min(radius, 9), Transparency = 1, Color = BLOOD },
			Enum.EasingStyle.Exponential
		)
	end
	for i = 1, spikes do
		local a = (i / spikes) * math.pi * 2 + math.random() * 0.3
		local r = ringFrom + math.random() * (ringTo - ringFrom)
		local p = ground + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		local lean = Vector3.new(math.sin(a) * 0.4, 0, -math.cos(a) * 0.4)
		task.delay(0.04 + r / radius * 0.3, function()
			spike(p, 3 + math.random() * 3, 1.2, lean, 0.5)
		end)
	end
end

local function charge(boss: BossHandle, duration: number)
	local pos = boss.Pose()
	if pos == nil then
		return
	end
	chargeAnchor.CFrame = CFrame.new(pos + Vector3.new(0, 4, 0))
	chargeIn.Enabled = true
	chargeLight.Brightness = 0
	chargeLight.Range = 16
	tween(chargeLight, duration, { Brightness = MAX_BRIGHTNESS }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	local orb = place("Ball", duration + 0.1, Vector3.one * 9, CFrame.new(pos + Vector3.new(0, 4, 0)), DARK, 0.85)
	if orb then
		orb.Part.Material = Enum.Material.ForceField
		tween(
			orb,
			duration,
			{ Size = Vector3.one * 2.5, Transparency = 0.35, Color = BRIGHT },
			Enum.EasingStyle.Quad,
			Enum.EasingDirection.In
		)
	end
	task.delay(duration, function()
		chargeIn.Enabled = false
		chargeLight.Brightness = 0
	end)
end

-- tentacles: her vuruşta kan halkası ve kırbaç izleri ---------------------------------------
local function lashPulse(boss: BossHandle, radius: number)
	local pos = boss.Pose()
	if pos == nil then
		return
	end
	local ground = groundAt(pos)
	local base = CFrame.new(ground) * FLAT + Vector3.new(0, 0.25, 0)
	local ring = place("Cylinder", 0.6, Vector3.new(0.25, 4, 4), base, BLOOD, 0.45)
	if ring then
		tween(ring, 0.45, { Size = Vector3.new(0.05, radius * 2, radius * 2), Transparency = 1 })
	end
	for _ = 1, 4 do
		local a = math.random() * math.pi * 2
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local len = radius * (0.35 + math.random() * 0.45)
		local cf = CFrame.lookAlong(ground + dir * (len / 2) + Vector3.new(0, 0.15, 0), dir)
		local lash = place("Block", 0.7, Vector3.new(0.5, 0.1, 0.5), cf, BRIGHT, 0)
		if lash then
			tween(lash, 0.12, { Size = Vector3.new(0.6, 0.1, len) }, Enum.EasingStyle.Quart)
			task.delay(0.15, function()
				tween(lash, 0.45, { Transparency = 1, Color = DARK })
			end)
		end
	end
	burst(ground + Vector3.new(0, 2, 0), 12, 2, 0, 0)
end

-- blood_dash: atılmanın yolunda kan izi -----------------------------------------------------
local function dashTrail(from: Vector3, to: Vector3)
	local a, b = groundAt(from), groundAt(to)
	local delta = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	if delta.Magnitude < 1 then
		return
	end
	local mid = (a + b) / 2 + Vector3.new(0, 0.15, 0)
	local cf = CFrame.lookAlong(mid, delta.Unit)
	local streak = place("Block", 1.6, Vector3.new(4, 0.12, delta.Magnitude), cf, BRIGHT, 0)
	if streak then
		tween(streak, 1.4, { Size = Vector3.new(1, 0.12, delta.Magnitude), Transparency = 1, Color = DARK })
	end
	local stain = place("Block", 2.2, Vector3.new(2.5, 0.08, delta.Magnitude), cf - Vector3.new(0, 0.04, 0), DARK, 0.1)
	if stain then
		stain.Part.Material = Enum.Material.SmoothPlastic
		task.delay(0.8, function()
			tween(stain, 1.2, { Transparency = 1 })
		end)
	end
	burst(b + Vector3.new(0, 1, 0), 20, 4, 4, 14)
end

local function bloodDash(boss: BossHandle, attack: Types.BossAttack)
	local dashTime = attack.Range / (attack.DashSpeed :: number)
	local t = attack.Telegraph
	for _ = 1, attack.Hits or 1 do
		task.delay(t, function()
			local from = boss.Pose()
			if from == nil then
				return
			end
			task.delay(dashTime, function()
				local to = boss.Pose()
				if to then
					dashTrail(from, to)
				end
			end)
		end)
		t += dashTime + (attack.HitInterval or 0.5)
	end
end

function DemonLordVFX.Init()
	local f = Instance.new("Folder")
	f.Name = "DemonLordVFX"
	f.Parent = workspace
	folder = f

	for kind, count in POOL_SIZES do
		free[kind] = {}
		for _ = 1, count do
			local part: BasePart
			if kind == "Wedge" then
				part = Instance.new("WedgePart")
			else
				local p = Instance.new("Part")
				p.Shape = if kind == "Ball"
					then Enum.PartType.Ball
					elseif kind == "Cylinder" then Enum.PartType.Cylinder
					else Enum.PartType.Block
				part = p
			end
			part.Name = kind
			part.Material = Enum.Material.Neon
			quietPart(part)
			part.Parent = folder
			local light: PointLight? = nil
			if kind == "Ball" then
				light = newLight(part)
			end
			table.insert(free[kind], { Part = part, Kind = kind, Light = light, Tweens = {}, Token = 0 })
		end
	end

	burstAnchor = newAnchor("BloodBurst")
	burstLight = newLight(burstAnchor)
	droplets = newEmitter(burstAnchor, {
		Color = ColorSequence.new(BRIGHT, BLOOD),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 0.1) }),
		Lifetime = NumberRange.new(0.5, 0.9),
		Speed = NumberRange.new(14, 26),
		Acceleration = Vector3.new(0, -60, 0),
		Drag = 1.5,
		SpreadAngle = Vector2.new(70, 70),
		EmissionDirection = Enum.NormalId.Top,
	})
	mist = newEmitter(burstAnchor, {
		Color = ColorSequence.new(BLOOD, DARK),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 5) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.6, 1),
		Speed = NumberRange.new(3, 7),
		SpreadAngle = Vector2.new(180, 180),
		LightEmission = 0.2,
	})

	chargeAnchor = newAnchor("BloodCharge")
	chargeLight = newLight(chargeAnchor)
	chargeIn = newEmitter(chargeAnchor, {
		Color = ColorSequence.new(BRIGHT, DARK),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1.1) }),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.3, 0.2),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Lifetime = NumberRange.new(0.45, 0.6),
		Speed = NumberRange.new(16, 22),
		Shape = Enum.ParticleEmitterShape.Sphere,
		ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		Rate = 60,
		Enabled = false,
	})
	-- Sphere yarıçapı anchor boyutundan gelir
	chargeAnchor.Size = Vector3.one * 18

	TelegraphRenderer.AddListener(onTelegraph)
end

-- attack nil: sadece faz değişti. previousPhase: bu bossun bilinen son fazı (yoksa nil).
function DemonLordVFX.OnAction(
	boss: BossHandle,
	attackId: string,
	attack: Types.BossAttack?,
	phase: number,
	_previousPhase: number?
)
	if folder == nil or attack == nil then
		return
	end
	local telegraph = attack.Telegraph
	if attackId == "blood_wave" then
		handMist(boss, telegraph + 0.2)
		task.delay(telegraph, bloodWave, boss, attack.Range, attack.Angle or 60, phase >= 2)
	elseif attackId == "blood_spikes" or attackId == "blood_spikes_p2" then
		handMist(boss, telegraph)
		bloodSpikes(attack)
	elseif attackId == "summon" then
		local radius = attack.Width or 18
		task.delay(telegraph, groundSlam, boss, radius, SUMMON_SPIKES, 6, 11)
	elseif attackId == "counter" then
		charge(boss, telegraph)
		task.delay(telegraph, groundSlam, boss, attack.Range, COUNTER_SPIKES, 5, attack.Range * 0.7)
	elseif attackId == "tentacles" then
		local radius = attack.Range
		for i = 1, attack.Hits or 1 do
			task.delay(telegraph + (i - 1) * (attack.HitInterval or FOLLOW_UP), lashPulse, boss, radius)
		end
	elseif attackId == "blood_dash" and attack.DashSpeed then
		bloodDash(boss, attack)
	end
end

return DemonLordVFX
