--!strict
-- The Demon of the Crescent Moon görsel efektleri (sadece istemci, hasar yok).
-- MobRenderer, sunucunun "BossAction" niteliğiyle gelen her saldırıda ve faz değişiminde OnAction'ı çağırır.
--   * Kılıç saldırıları: kılıçta mor hilal izi (Trail); vuruş anlarında önünde mor hilal kesikleri.
--   * Moonfall: iniş anında ay şeklinde şok dalgası, yerde mor çatlaklar, toz ve taş parçaları.
--   * Faz 2 geçişi: bossun çevresinde dönen mor ay bıçakları, sonra dışa savrulup söner.
-- Zamanlar Config'teki saldırı değerlerinden (Telegraph, Hits, HitInterval, DashSpeed) gelir; sunucudaki
-- vuruş anıyla aynı hesap (BossRunner). Parçalar, ışıklar ve yayıcılar Init'te havuza alınır; oyun
-- sırasında Instance yaratılmaz (kılıç izi model kopyası başına bir kez, ilk saldırıda kurulur).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Types = require(game:GetService("ReplicatedStorage").Shared.Types)
local ModelTemplate = require(script.Parent.ModelTemplate)

-- Bossun o anki görünümü: ayak konumu ve yönü (yaw), kılıç kemiği. Boss görünmüyorsa nil.
export type BossHandle = {
	Pose: () -> (Vector3?, number?),
	Sword: () -> Bone?,
	Bone: (name: string) -> Bone?,
}

local PURPLE = Color3.fromRGB(130, 70, 255)
local PURPLE_DEEP = Color3.fromRGB(70, 10, 140)
local PALE = Color3.fromRGB(225, 200, 255)
local MOON = Color3.fromRGB(240, 225, 255)
local CRACK = Color3.fromRGB(130, 40, 235)
local CRACK_EDGE = Color3.fromRGB(20, 10, 30)

local PARK = CFrame.new(0, 5300, 0)
local FLAT = CFrame.Angles(0, 0, math.pi / 2) -- silindiri yere yatır

-- Kılıç kemiği: bıçak kemiğin YZ düzleminde, +Y'den -Z'ye ~25° yatık uzanır (Studio'da işaretlerle ölçüldü).
local BLADE_AXIS = Vector3.new(0, math.cos(math.rad(25)), -math.sin(math.rad(25)))
local BLADE_FROM = 3 -- bıçağın ortasından uca (iz ince kalsın)
local BLADE_TO = 10 -- uç
local TRAIL_TAIL = 0.6 -- sn; son vuruştan sonra iz bu kadar daha açık

local RAY_UP = 6
local RAY_DOWN = 40
local FOLLOW_UP = 0.35 -- HitInterval yoksa (BossRunner ile aynı varsayılan)

local CRACKS = 9 -- moonfall çatlak ışını (her biri 2 parça + gölge)
local BLADE_COUNT = 6
local ORBIT_TIME = 3.2
local ORBIT_RADIUS = 7
local ORBIT_SPEED = 2.6 -- radyan/sn

local POOL_SIZES: { [string]: number } = {
	Block = CRACKS * 4 + 8,
	Ball = 4,
	Cylinder = 8,
	Crescent = 16,
}
local CHARGE_RADIUS = 9 -- Great Slash kurulurken mor enerjinin toplandığı küre yarıçapı

local SLASH_ATTACKS: { [string]: boolean } = {
	crescent_slash = true,
	moon_dance = true,
	piercing_moon = true,
	moon_pursuit = true,
	moonfall = true,
	lunar_execution = true,
	crescent_barrage = true,
	moon_wheel = true,
	great_slash = true,
	slash_barrage = true,
}

type Pooled = {
	Part: BasePart,
	Kind: string,
	Light: PointLight?,
	Tweens: { Tween },
	Token: number,
}

local CrescentMoonVFX = {}

local folder: Folder? = nil
local free: { [string]: { Pooled } } = {}
local crescentOffset = CFrame.identity
local crescentSize = Vector3.new(9.8, 0.4, 4.1)
local trails: { [Bone]: { Trail: Trail, Until: number } } = {}

-- Moonfall ve faz 2 için sabit çapalar (yayıcı + ışık)
local impactAnchor: BasePart
local impactLight: PointLight
local sparks: ParticleEmitter
local dust: ParticleEmitter
local rocks: ParticleEmitter
local auraAnchor: BasePart
local auraLight: PointLight
local wisps: ParticleEmitter
local blades: { BasePart } = {}
local bladeTrails: { Trail } = {}
local orbitConnection: RBXScriptConnection? = nil
-- Great Slash ve Slash Barrage: kılıçta toplanan enerji ve vuruş kıvılcımları
local chargeAnchor: BasePart
local chargeLight: PointLight
local chargeIn: ParticleEmitter
local slashSparks: ParticleEmitter
local sparkAnchor: BasePart
local chargeToken = 0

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
	light.Color = PURPLE
	light.Brightness = 0
	light.Shadows = false
	light.Parent = parent
	return light
end

local function newEmitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Rate = 0
	e.LightEmission = 1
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
	local list = free[kind]
	local entry = table.remove(list)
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

local function tweenLight(entry: Pooled, time: number, goal: { [string]: any })
	local light = entry.Light
	if light then
		local t = TweenService:Create(light, TweenInfo.new(time), goal)
		table.insert(entry.Tweens, t)
		t:Play()
	end
end

local function place(
	kind: string,
	life: number,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	transparency: number
): Pooled?
	local entry = take(kind, life)
	if entry == nil then
		return nil
	end
	local part = entry.Part
	part.Size = size
	part.CFrame = if kind == "Crescent" then cframe * crescentOffset else cframe
	part.Color = color
	part.Transparency = transparency
	part.Material = Enum.Material.Neon
	return entry
end

-- Kılıç izi -----------------------------------------------------------------------------------
local function trailOf(sword: Bone): Trail?
	local entry = trails[sword]
	if entry and entry.Trail.Parent then
		return entry.Trail
	end
	local part = sword:FindFirstAncestorWhichIsA("BasePart")
	if part == nil then
		return nil
	end
	local a0 = Instance.new("Bone")
	a0.Name = "VFX_BladeBase"
	a0.Position = BLADE_AXIS * BLADE_FROM
	a0.Parent = sword
	local a1 = Instance.new("Bone")
	a1.Name = "VFX_BladeTip"
	a1.Position = BLADE_AXIS * BLADE_TO
	a1.Parent = sword
	local trail = Instance.new("Trail")
	trail.Name = "VFX_CrescentTrail"
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, PALE),
		ColorSequenceKeypoint.new(0.35, PURPLE),
		ColorSequenceKeypoint.new(1, PURPLE_DEEP),
	})
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(0.5, 0.7),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(1, 0.35),
	})
	trail.Lifetime = 0.16
	trail.MinLength = 0.05
	trail.LightEmission = 1
	trail.LightInfluence = 0
	trail.Enabled = false
	trail.Parent = part
	trails[sword] = { Trail = trail, Until = 0 }
	return trail
end

-- İzi en az `duration` sn açık tutar (üst üste saldırıda süre uzar).
local function showTrail(boss: BossHandle, duration: number)
	local sword = boss.Sword()
	local trail = sword and trailOf(sword)
	if sword == nil or trail == nil then
		return
	end
	local entry = trails[sword]
	local untilTime = os.clock() + duration
	if untilTime <= entry.Until then
		return
	end
	entry.Until = untilTime
	trail.Enabled = true
	task.delay(duration, function()
		if os.clock() >= entry.Until - 0.01 then
			trail.Enabled = false
		end
	end)
end

-- Vuruş anında bossun önünde savrulan hilal kesik (önde parlak, arkada solgun ikinci kat).
local function slashArc(boss: BossHandle, reach: number, scale: number, tilt: number)
	local pos, yaw = boss.Pose()
	if pos == nil or yaw == nil then
		return
	end
	local forward = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
	local center = pos + Vector3.new(0, 3.5, 0) + forward * (reach * 0.3)
	local look = CFrame.lookAlong(center, forward) * CFrame.Angles(0, 0, tilt)
	local size = crescentSize * scale
	local arc = place("Crescent", 0.45, size, look, PURPLE, 0.05)
	if arc then
		if arc.Light then
			arc.Light.Brightness = 4
			arc.Light.Range = 10 * scale
		end
		tween(
			arc,
			0.35,
			{ CFrame = look * CFrame.new(0, 0, -reach * 0.6) * crescentOffset, Size = size * 1.35, Transparency = 1 }
		)
		tweenLight(arc, 0.35, { Brightness = 0 })
	end
	local ghost = place("Crescent", 0.4, size * 0.85, look * CFrame.new(0, 0, 0.6), PALE, 0.35)
	if ghost then
		tween(ghost, 0.3, { CFrame = look * CFrame.new(0, 0, -reach * 0.45) * crescentOffset, Transparency = 1 })
	end
end

-- Moonfall: ay şeklinde şok dalgası ve yer çatlakları -------------------------------------------
local function moonfallImpact(position: Vector3, radius: number)
	local ground = groundAt(position)
	local base = CFrame.new(ground)

	impactAnchor.CFrame = base + Vector3.new(0, 0.5, 0)
	impactLight.Brightness = 5
	impactLight.Range = radius * 2.5
	tween(impactLight, 0.7, { Brightness = 0 })

	-- Dolunay parlaması: yerden yükselen solgun küre
	local moon = place("Ball", 0.6, Vector3.one * 2, base + Vector3.new(0, 1, 0), MOON, 0.1)
	if moon then
		tween(
			moon,
			0.45,
			{ Size = Vector3.one * radius * 1.1, Transparency = 1, Color = PURPLE },
			Enum.EasingStyle.Exponential
		)
	end

	-- Şok dalgası: iki halka (dış mor, iç solgun) yerde genişler
	local ring = place("Cylinder", 0.8, Vector3.new(0.3, 2, 2), base * FLAT + Vector3.new(0, 0.25, 0), PURPLE, 0)
	if ring then
		tween(ring, 0.55, { Size = Vector3.new(0.05, radius * 2.4, radius * 2.4), Transparency = 1 })
	end
	local inner = place("Cylinder", 0.7, Vector3.new(0.35, 1, 1), base * FLAT + Vector3.new(0, 0.3, 0), PALE, 0.2)
	if inner then
		tween(inner, 0.4, { Size = Vector3.new(0.05, radius * 1.6, radius * 1.6), Transparency = 1 })
	end

	-- Ay şekli: yerde yatan büyük hilal, dönerek açılır
	local lying = base * CFrame.Angles(0, math.random() * math.pi * 2, 0) + Vector3.new(0, 0.35, 0)
	local moonSize = crescentSize * (radius / 7)
	local crescent = place("Crescent", 1.1, moonSize, lying, MOON, 0.05)
	if crescent then
		tween(crescent, 0.9, {
			CFrame = lying * CFrame.Angles(0, math.rad(50), 0) * crescentOffset,
			Size = moonSize * 1.6,
			Transparency = 1,
			Color = PURPLE,
		})
	end

	-- Yer çatlakları: merkezden dışa ışınlar, her biri iki kırık parçalı, altında koyu gölge
	for i = 1, CRACKS do
		local angle = (i - 1) / CRACKS * math.pi * 2 + (math.random() - 0.5) * 0.5
		local length = radius * (0.55 + math.random() * 0.5)
		local bend = (math.random() - 0.5) * 0.7
		local from = ground + Vector3.new(0, 0.12, 0)
		for s = 1, 2 do
			local dirAngle = if s == 1 then angle else angle + bend
			local segLength = length * (if s == 1 then 0.55 else 0.45)
			local width = if s == 1 then 0.55 else 0.35
			local dir = Vector3.new(math.cos(dirAngle), 0, math.sin(dirAngle))
			local cf = CFrame.lookAlong(from + dir * segLength / 2, dir)
			local open = 0.18 + 0.1 * s
			local crack = place("Block", 2.6, Vector3.new(width, 0.08, 0.1), cf, CRACK, 0)
			if crack then
				tween(crack, open, { Size = Vector3.new(width, 0.08, segLength) }, Enum.EasingStyle.Quart)
				task.delay(1.2, function()
					tween(
						crack,
						1.3,
						{ Transparency = 1, Color = PURPLE_DEEP },
						Enum.EasingStyle.Sine,
						Enum.EasingDirection.In
					)
				end)
			end
			local edge =
				place("Block", 2.6, Vector3.new(width * 2.2, 0.06, 0.1), cf - Vector3.new(0, 0.02, 0), CRACK_EDGE, 0.25)
			if edge then
				edge.Part.Material = Enum.Material.SmoothPlastic
				tween(edge, open, { Size = Vector3.new(width * 2.2, 0.06, segLength) }, Enum.EasingStyle.Quart)
				task.delay(1.4, function()
					tween(edge, 1.1, { Transparency = 1 })
				end)
			end
			from += dir * segLength
		end
	end

	sparks.Speed = NumberRange.new(radius * 1.5, radius * 3)
	dust.Speed = NumberRange.new(radius * 0.8, radius * 1.6)
	sparks:Emit(60)
	dust:Emit(30)
	rocks:Emit(18)
end

-- Great Slash / Slash Barrage kurulması: bossun çevresinden mor enerji içe toplanır, ışık giderek parlar.
-- `duration` sn sürer; boss görünmezse erken söner.
local function charge(boss: BossHandle, duration: number, strength: number)
	chargeToken += 1
	local token = chargeToken
	local start = os.clock()
	chargeAnchor.Size = Vector3.one * CHARGE_RADIUS * 2 * strength
	chargeIn.Rate = 110 * strength
	chargeIn.Enabled = true
	task.spawn(function()
		while chargeToken == token do
			local t = os.clock() - start
			local pos = boss.Pose()
			if pos == nil or t >= duration then
				break
			end
			chargeAnchor.CFrame = CFrame.new(pos + Vector3.new(0, 4, 0))
			local p = t / duration
			chargeLight.Brightness = 0.5 + 3 * p * (0.6 + 0.4 * math.sin(t * (10 + 25 * p)))
			chargeLight.Range = 8 + 8 * p * strength
			task.wait()
		end
		if chargeToken == token then
			chargeIn.Enabled = false
			chargeLight.Brightness = 0
		end
	end)
end

local function forwardOf(boss: BossHandle): (Vector3?, Vector3)
	local pos, yaw = boss.Pose()
	if pos == nil or yaw == nil then
		return nil, Vector3.new(0, 0, -1)
	end
	return pos, Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
end

-- Great Slash'ın bırakılışı: dev çapraz hilal, parlama, halka ve yerde kesiğin yönünde uzanan iz.
local function greatSlashRelease(boss: BossHandle, length: number, width: number)
	local pos, forward = forwardOf(boss)
	if pos == nil then
		return
	end
	local scale = width / crescentSize.X
	local center = pos + Vector3.new(0, 4, 0) + forward * 4
	local look = CFrame.lookAlong(center, forward) * CFrame.Angles(0, 0, math.rad(35))
	local size = crescentSize * scale
	local arc = place("Crescent", 0.6, size, look, MOON, 0)
	if arc then
		if arc.Light then
			arc.Light.Brightness = 5
			arc.Light.Range = width * 0.8
		end
		tween(arc, 0.5, {
			CFrame = look * CFrame.new(0, 0, -10) * crescentOffset,
			Size = size * 1.25,
			Transparency = 1,
			Color = PURPLE,
		})
		tweenLight(arc, 0.5, { Brightness = 0 })
	end
	local ghost = place("Crescent", 0.55, size * 0.9, look * CFrame.new(0, 0, 1.2), PURPLE, 0.25)
	if ghost then
		tween(ghost, 0.45, { CFrame = look * CFrame.new(0, 0, -7) * crescentOffset, Transparency = 1 })
	end

	local ground = groundAt(pos)
	local flash = place("Ball", 0.4, Vector3.one * 3, CFrame.new(center), MOON, 0.5)
	if flash then
		tween(
			flash,
			0.35,
			{ Size = Vector3.one * width * 0.5, Transparency = 1, Color = PURPLE },
			Enum.EasingStyle.Exponential
		)
	end
	local ring =
		place("Cylinder", 0.7, Vector3.new(0.3, 2, 2), CFrame.new(ground) * FLAT + Vector3.new(0, 0.25, 0), PURPLE, 0)
	if ring then
		tween(ring, 0.5, { Size = Vector3.new(0.05, width * 1.6, width * 1.6), Transparency = 1 })
	end
	-- Yerdeki kesik izi: bossun önünden kesiğin uçtuğu yöne uzanan mor yarık ve koyu kenarı
	local scarCenter = Vector3.new(ground.X, ground.Y + 0.12, ground.Z) + forward * (length / 2 + 2)
	local scarCf = CFrame.lookAlong(scarCenter, forward)
	local scar = place("Block", 2.4, Vector3.new(1.1, 0.08, 0.1), scarCf - forward * (length / 2), CRACK, 0)
	if scar then
		tween(scar, length / 45, { Size = Vector3.new(1.1, 0.08, length), CFrame = scarCf }, Enum.EasingStyle.Linear)
		task.delay(1.1, function()
			tween(scar, 1.2, { Transparency = 1, Color = PURPLE_DEEP }, Enum.EasingStyle.Sine, Enum.EasingDirection.In)
		end)
	end
	local edge = place(
		"Block",
		2.4,
		Vector3.new(2.6, 0.06, 0.1),
		scarCf - forward * (length / 2) - Vector3.new(0, 0.02, 0),
		CRACK_EDGE,
		0.25
	)
	if edge then
		edge.Part.Material = Enum.Material.SmoothPlastic
		tween(
			edge,
			length / 45,
			{ Size = Vector3.new(2.6, 0.06, length), CFrame = scarCf - Vector3.new(0, 0.02, 0) },
			Enum.EasingStyle.Linear
		)
		task.delay(1.3, function()
			tween(edge, 1, { Transparency = 1 })
		end)
	end
	sparkAnchor.CFrame = CFrame.lookAlong(center, forward)
	slashSparks:Emit(45)
end

-- Slash Barrage'ın tek vuruşu: sağa sola gidip gelen yatay hilal ve kıvılcım.
local function barrageHit(boss: BossHandle, index: number)
	local pos, forward = forwardOf(boss)
	if pos == nil then
		return
	end
	local tilt = if index % 2 == 0 then math.rad(-14) else math.rad(14)
	local center = pos + Vector3.new(0, 3.6, 0) + forward * 3
	local look = CFrame.lookAlong(center, forward) * CFrame.Angles(0, 0, tilt)
	local size = crescentSize * 1.2
	local arc = place("Crescent", 0.35, size, look, PURPLE, 0.05)
	if arc then
		if arc.Light then
			arc.Light.Brightness = 3
			arc.Light.Range = 12
		end
		tween(arc, 0.28, { CFrame = look * CFrame.new(0, 0, -6) * crescentOffset, Size = size * 1.3, Transparency = 1 })
		tweenLight(arc, 0.28, { Brightness = 0 })
	end
	sparkAnchor.CFrame = CFrame.lookAlong(center, forward)
	slashSparks:Emit(12)
end

-- Faz 2 geçişi: dönen ay bıçakları ---------------------------------------------------------------
local function phaseTwoBlades(boss: BossHandle)
	local pos = boss.Pose()
	if pos == nil then
		return
	end
	if orbitConnection then
		orbitConnection:Disconnect()
	end
	local start = os.clock()

	local ring = place(
		"Cylinder",
		1,
		Vector3.new(0.3, 2, 2),
		CFrame.new(groundAt(pos)) * FLAT + Vector3.new(0, 0.3, 0),
		PURPLE,
		0
	)
	if ring then
		tween(ring, 0.8, { Size = Vector3.new(0.05, 40, 40), Transparency = 1 })
	end
	auraAnchor.CFrame = CFrame.new(pos + Vector3.new(0, 4, 0))
	auraLight.Brightness = 2.5
	wisps.Enabled = true
	wisps:Emit(40)
	for i, blade in blades do
		blade.Transparency = 1
		bladeTrails[i].Enabled = true
	end

	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local t = os.clock() - start
		local center = boss.Pose()
		if center == nil or t >= ORBIT_TIME then
			connection:Disconnect()
			orbitConnection = nil
			wisps.Enabled = false
			tween(auraLight, 0.6, { Brightness = 0 })
			-- bıçaklar dışa savrulur ve söner, sonra park yerine döner
			for i, blade in blades do
				local angle = (i - 1) / BLADE_COUNT * math.pi * 2 + t * ORBIT_SPEED
				local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
				tween(
					blade,
					0.6,
					{ CFrame = blade.CFrame + out * 22, Transparency = 1 },
					Enum.EasingStyle.Quad,
					Enum.EasingDirection.In
				)
			end
			task.delay(0.7, function()
				if orbitConnection == nil then
					for i, blade in blades do
						bladeTrails[i].Enabled = false
						blade.CFrame = PARK
					end
					auraAnchor.CFrame = PARK
				end
			end)
			return
		end
		local c = center :: Vector3
		auraAnchor.CFrame = CFrame.new(c.X, c.Y + 4, c.Z)
		-- açılış: yarıçap ve görünürlük ilk 0.4 sn'de büyür; bıçaklar yukarı aşağı dalgalanır
		local grow = math.clamp(t / 0.4, 0, 1)
		local radius = ORBIT_RADIUS * (0.3 + 0.7 * grow)
		for i, blade in blades do
			local angle = (i - 1) / BLADE_COUNT * math.pi * 2 + t * ORBIT_SPEED
			local cos, sin = math.cos(angle), math.sin(angle)
			local p = Vector3.new(c.X + cos * radius, c.Y + 3.5 + math.sin(t * 3 + i) * 1.2, c.Z + sin * radius)
			-- hilal teğet yönde uçar, hafif içe yatık
			blade.CFrame = CFrame.lookAlong(p, Vector3.new(-sin, 0, cos))
				* CFrame.Angles(0, 0, math.rad(20))
				* crescentOffset
			blade.Transparency = 1 - 0.9 * grow
		end
	end)
	orbitConnection = connection
end

-- Saldırının toplam süresi (uyarı + ek vuruşlar + atılma), MobRenderer'daki hesapla aynı.
local function durationOf(attack: Types.BossAttack): number
	local duration = attack.Telegraph + ((attack.Hits or 1) - 1) * (attack.HitInterval or FOLLOW_UP)
	local dashSpeed = attack.DashSpeed
	if dashSpeed and dashSpeed > 0 then
		duration += attack.Range / dashSpeed
	end
	return duration
end

-- Hilal parçası: Assets/Projectiles/Crescent mesh'i (yoksa ince neon blok). Kavis -Z'ye bakar.
local crescentTemplate: BasePart? = nil
local function newCrescentPart(): BasePart
	local part: BasePart
	if crescentTemplate then
		part = crescentTemplate:Clone()
	else
		local block = Instance.new("Part")
		block.Size = crescentSize
		part = block
	end
	part.Name = "Crescent"
	part.Material = Enum.Material.Neon
	quietPart(part)
	part.Parent = folder
	return part
end

function CrescentMoonVFX.Init()
	local f = Instance.new("Folder")
	f.Name = "CrescentMoonVFX"
	f.Parent = workspace
	folder = f

	local model = ModelTemplate.FromAssets("Projectiles", "Crescent", "CrescentMoonVFX")
	local root = model and model:FindFirstChild("Root")
	if model and root and root:IsA("BasePart") then
		root:ClearAllChildren()
		crescentTemplate = root
		crescentSize = root.Size
		crescentOffset = (model :: Model):GetPivot():ToObjectSpace(root.CFrame)
	end

	for kind, count in POOL_SIZES do
		free[kind] = {}
		for _ = 1, count do
			local part: BasePart
			if kind == "Crescent" then
				part = newCrescentPart()
			else
				local p = Instance.new("Part")
				p.Name = kind
				p.Shape = if kind == "Ball"
					then Enum.PartType.Ball
					elseif kind == "Cylinder" then Enum.PartType.Cylinder
					else Enum.PartType.Block
				p.Material = Enum.Material.Neon
				quietPart(p)
				p.Parent = f
				part = p
			end
			local entry: Pooled = {
				Part = part,
				Kind = kind,
				Light = if kind == "Crescent" then newLight(part) else nil,
				Tweens = {},
				Token = 0,
			}
			table.insert(free[kind], entry)
		end
	end

	impactAnchor = newAnchor("MoonfallAnchor")
	impactLight = newLight(impactAnchor)
	sparks = newEmitter(impactAnchor, {
		Color = ColorSequence.new(PALE, PURPLE),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) }),
		Lifetime = NumberRange.new(0.4, 0.9),
		Drag = 3,
		Acceleration = Vector3.new(0, -30, 0),
		SpreadAngle = Vector2.new(70, 70),
		EmissionDirection = Enum.NormalId.Top,
	})
	dust = newEmitter(impactAnchor, {
		Color = ColorSequence.new(Color3.fromRGB(90, 70, 110), Color3.fromRGB(40, 30, 50)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 6) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.8, 1.5),
		Drag = 4,
		SpreadAngle = Vector2.new(180, 10),
		EmissionDirection = Enum.NormalId.Top,
		LightEmission = 0,
		RotSpeed = NumberRange.new(-60, 60),
	})
	rocks = newEmitter(impactAnchor, {
		Color = ColorSequence.new(Color3.fromRGB(60, 50, 70)),
		Size = NumberSequence.new(0.45),
		Lifetime = NumberRange.new(0.6, 1),
		Speed = NumberRange.new(15, 30),
		Acceleration = Vector3.new(0, -60, 0),
		SpreadAngle = Vector2.new(45, 45),
		EmissionDirection = Enum.NormalId.Top,
		LightEmission = 0,
		RotSpeed = NumberRange.new(-300, 300),
	})

	chargeAnchor = newAnchor("SlashCharge")
	chargeLight = newLight(chargeAnchor)
	chargeIn = newEmitter(chargeAnchor, {
		Color = ColorSequence.new(PURPLE_DEEP, PALE),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.4),
			NumberSequenceKeypoint.new(0.7, 1.2),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.3, 0.2),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Lifetime = NumberRange.new(0.45, 0.6),
		Speed = NumberRange.new(14, 18),
		Shape = Enum.ParticleEmitterShape.Sphere,
		ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		Enabled = false,
	})
	sparkAnchor = newAnchor("SlashSparks")
	slashSparks = newEmitter(sparkAnchor, {
		Color = ColorSequence.new(MOON, PURPLE),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 0) }),
		Lifetime = NumberRange.new(0.25, 0.5),
		Speed = NumberRange.new(25, 45),
		Drag = 5,
		SpreadAngle = Vector2.new(35, 15),
		EmissionDirection = Enum.NormalId.Front,
	})

	auraAnchor = newAnchor("PhaseTwoAura")
	auraLight = newLight(auraAnchor)
	auraLight.Range = 24
	wisps = newEmitter(auraAnchor, {
		Color = ColorSequence.new(PALE, PURPLE_DEEP),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.6, 1.1),
		Speed = NumberRange.new(4, 10),
		SpreadAngle = Vector2.new(180, 180),
		Rate = 40,
		Enabled = false,
	})

	for i = 1, BLADE_COUNT do
		local blade = newCrescentPart()
		blade.Name = "MoonBlade"
		blade.Size = crescentSize * 0.55
		blade.Color = PURPLE
		local half = blade.Size.X * 0.4
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(-half, 0, 0)
		a0.Parent = blade
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(half, 0, 0)
		a1.Parent = blade
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = a0, a1
		trail.Color = ColorSequence.new(PURPLE, PURPLE_DEEP)
		trail.Transparency = NumberSequence.new(0.3, 1)
		trail.Lifetime = 0.25
		trail.LightEmission = 1
		trail.LightInfluence = 0
		trail.Enabled = false
		trail.Parent = blade
		blades[i] = blade
		bladeTrails[i] = trail
	end
end

-- attack nil: sadece faz değişti. previousPhase: bu bossun bilinen son fazı (yoksa nil).
function CrescentMoonVFX.OnAction(
	boss: BossHandle,
	attackId: string,
	attack: Types.BossAttack?,
	phase: number,
	previousPhase: number?
)
	if folder == nil then
		return
	end
	if previousPhase and phase > previousPhase and phase >= 2 then
		phaseTwoBlades(boss)
	end
	if attack == nil or not SLASH_ATTACKS[attackId] then
		return
	end
	showTrail(boss, durationOf(attack) + TRAIL_TAIL)

	local telegraph = attack.Telegraph
	if attackId == "moonfall" then
		local radius = attack.Width or 12
		task.delay(telegraph, function()
			local pos = boss.Pose()
			if pos then
				moonfallImpact(pos, radius)
			end
		end)
	elseif attackId == "moon_dance" then
		local hits = attack.Hits or 1
		for i = 1, hits do
			local final = i == hits
			task.delay(telegraph + (i - 1) * (attack.HitInterval or FOLLOW_UP), function()
				local reach = if final then attack.FinalRange or attack.Range else attack.Range
				local tilt = if final then 0 elseif i % 2 == 0 then math.rad(-30) else math.rad(30)
				slashArc(boss, reach, if final then 1.5 else 0.9, tilt)
			end)
		end
	elseif attackId == "great_slash" then
		charge(boss, telegraph, 1)
		local length = attack.ProjectileRange or attack.Range
		local width = attack.Width or 24
		task.delay(telegraph, function()
			greatSlashRelease(boss, length, width)
		end)
	elseif attackId == "slash_barrage" then
		charge(boss, telegraph, 0.6)
		local hits = attack.Hits or 1
		for i = 1, hits do
			task.delay(telegraph + (i - 1) * (attack.HitInterval or FOLLOW_UP), function()
				barrageHit(boss, i)
			end)
		end
	elseif attackId == "crescent_slash" or attackId == "lunar_execution" then
		task.delay(telegraph, function()
			slashArc(boss, 14, 1.3, math.rad(15))
		end)
	end
end

return CrescentMoonVFX
