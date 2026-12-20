--!strict
-- Upper Moon Warrior görsel efektleri (sadece istemci, hasar yok). Tema: buz mavisi dövüş enerjisi, yere vuruşta
-- yıldız patlaması ve şok halkaları. MobRenderer, sunucunun "BossAction" niteliğiyle gelen her saldırıda OnAction'ı çağırır.
--   * shockwave: kollar başın üstündeyken yumrukların arasında enerji toplanır; vuruşta yıldız patlaması, şok halkası,
--     çatlaklar ve kıvılcımlar.
--   * combo: her yumrukta yumrukta parlama ve öndeki koniye yayılan şok yayı.
--   * dash: koşu boyunca mavi iz, sonunda yumruk patlaması.
--   * fist_barrage: her yumrukta parlama ve öne fırlayan hayalet yumruk.
--   * leap_slam: kalkışta toz halkası, inişte büyük yıldız patlaması, şok halkası, çatlaklar ve kıvılcımlar.
-- Zamanlar Config'teki saldırı değerlerinden (Telegraph, Hits, HitInterval, DashSpeed, LeapTime) gelir; BossRunner
-- ile aynı hesap. Parçalar, ışık ve yayıcılar Init'te havuza alınır; oyun sırasında Instance yaratılmaz.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Config = require(ReplicatedStorage.Shared.Config)
local ModelTemplate = require(script.Parent.ModelTemplate)

-- MobRenderer'ın verdiği boss görünümü: ayak konumu ve yön, kemikler.
export type BossHandle = {
	Pose: () -> (Vector3?, number?),
	Sword: () -> Bone?,
	Bone: (name: string) -> Bone?,
}

local CYAN = Color3.fromRGB(80, 200, 255)
local ICE = Color3.fromRGB(205, 245, 255)
local DEEP = Color3.fromRGB(25, 70, 170)
local CRACK = Color3.fromRGB(30, 34, 48)
local DUST = Color3.fromRGB(170, 160, 150)

local PARK = CFrame.new(0, 5600, 0)
local FLAT = CFrame.Angles(0, 0, math.pi / 2) -- silindiri yere yatır
local RAY_UP = 6
local RAY_DOWN = 40
local FOLLOW_UP = 0.35 -- HitInterval yoksa (BossRunner ile aynı varsayılan)
local ARM_REACH = 2.1 * Config.Swarm.BossModelScale -- kol kemiğinden yumruğa (model ölçeğinde, kemiğin +Y yönünde)
local MAX_LIGHT_RANGE = 20
local MAX_BRIGHTNESS = 3

local POOL_SIZES: { [string]: number } = {
	Block = 240,
	Ball = 16,
	Cylinder = 40,
}

type Pooled = {
	Part: BasePart,
	Kind: string,
	Tweens: { Tween },
	Token: number,
}

local UpperMoonVFX = {}

local folder: Folder? = nil
local free: { [string]: { Pooled } } = {}
local lightAnchor: BasePart
local light: PointLight
local sparks: ParticleEmitter
local dust: ParticleEmitter
local chargeAnchor: BasePart
local chargeIn: ParticleEmitter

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

-- Havuz ------------------------------------------------------------------------------------
local function newPooled(kind: string): Pooled
	local part = Instance.new("Part")
	part.Name = "UMW_" .. kind
	part.Shape = if kind == "Ball"
		then Enum.PartType.Ball
		elseif kind == "Cylinder" then Enum.PartType.Cylinder
		else Enum.PartType.Block
	part.Material = Enum.Material.Neon
	quietPart(part)
	part.Parent = folder
	return { Part = part, Kind = kind, Tweens = {}, Token = 0 }
end

local function release(item: Pooled)
	for _, tween in item.Tweens do
		tween:Cancel()
	end
	table.clear(item.Tweens)
	item.Part.Transparency = 1
	item.Part.CFrame = PARK
	table.insert(free[item.Kind], item)
end

local function take(kind: string): Pooled?
	local list = free[kind]
	local item = table.remove(list)
	if item then
		item.Token += 1
	end
	return item
end

local function tween(
	item: Pooled,
	time: number,
	goal: { [string]: any },
	style: Enum.EasingStyle?,
	dir: Enum.EasingDirection?
)
	local t = TweenService:Create(
		item.Part,
		TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out),
		goal
	)
	table.insert(item.Tweens, t)
	t:Play()
end

-- life sonra havuza döner (başka bir kullanım tarafından yeniden alınmadıysa)
local function releaseAfter(item: Pooled, life: number)
	local token = item.Token
	task.delay(life, function()
		if item.Token == token then
			release(item)
		end
	end)
end

-- Temel efektler -------------------------------------------------------------------------------
local function lightBurst(position: Vector3, range: number, duration: number)
	lightAnchor.CFrame = CFrame.new(position + Vector3.new(0, 2, 0))
	light.Range = math.min(range, MAX_LIGHT_RANGE)
	light.Brightness = MAX_BRIGHTNESS
	TweenService
		:Create(light, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0 })
		:Play()
end

local function emitSparks(position: Vector3, count: number)
	lightAnchor.CFrame = CFrame.new(position)
	sparks:Emit(count)
end

local function emitDust(position: Vector3, count: number)
	lightAnchor.CFrame = CFrame.new(position)
	dust:Emit(count)
end

-- Yumrukta parlayan top: büyüyüp söner.
local function flash(position: Vector3, size: number, duration: number, color: Color3?)
	local item = take("Ball")
	if item == nil then
		return
	end
	local part = item.Part
	part.Color = color or ICE
	part.Size = Vector3.one * size * 0.4
	part.CFrame = CFrame.new(position)
	part.Transparency = 0.05
	tween(item, duration, { Size = Vector3.one * size, Transparency = 1 })
	releaseAfter(item, duration + 0.05)
end

-- Yerde büyüyen şok halkası (yassı silindir).
local function ring(
	center: Vector3,
	radius: number,
	duration: number,
	color: Color3?,
	startRadius: number?,
	startTransparency: number?
)
	local item = take("Cylinder")
	if item == nil then
		return
	end
	local part = item.Part
	local r0 = startRadius or radius * 0.2
	part.Color = color or CYAN
	part.Size = Vector3.new(0.25, r0 * 2, r0 * 2)
	part.CFrame = CFrame.new(center + Vector3.new(0, 0.15, 0)) * FLAT
	part.Transparency = startTransparency or 0.2
	tween(item, duration, { Size = Vector3.new(0.12, radius * 2, radius * 2), Transparency = 1 })
	releaseAfter(item, duration + 0.05)
end

-- Yerde ince parlak çubuk: a'dan b'ye. grow: ortadan uzayarak çıkar.
local function groundBar(
	a: Vector3,
	b: Vector3,
	width: number,
	color: Color3,
	hold: number,
	fade: number,
	grow: number?
)
	local item = take("Block")
	if item == nil then
		return
	end
	local part = item.Part
	local mid = (a + b) / 2
	local len = (b - a).Magnitude
	local cf = CFrame.lookAt(mid, b)
	part.Color = color
	part.Transparency = 0.05
	if grow and grow > 0 then
		part.Size = Vector3.new(width, 0.12, 0.1)
		part.CFrame = CFrame.lookAt(a, b) * CFrame.new(0, 0, -0.05)
		tween(item, grow, { Size = Vector3.new(width, 0.12, len), CFrame = cf }, Enum.EasingStyle.Quart)
	else
		part.Size = Vector3.new(width, 0.12, len)
		part.CFrame = cf
	end
	local token = item.Token
	task.delay((grow or 0) + hold, function()
		if item.Token == token then
			tween(item, fade, { Transparency = 1 })
		end
	end)
	releaseAfter(item, (grow or 0) + hold + fade + 0.05)
end

-- Yerden yükselen ince ışık sütunu.
local function lightPillar(base: Vector3, height: number, duration: number)
	local item = take("Block")
	if item == nil then
		return
	end
	local part = item.Part
	part.Color = ICE
	part.Size = Vector3.new(0.3, 0.2, 0.3)
	part.CFrame = CFrame.new(base + Vector3.new(0, 0.1, 0))
	part.Transparency = 0.25
	tween(item, duration, {
		Size = Vector3.new(0.12, height, 0.12),
		CFrame = CFrame.new(base + Vector3.new(0, height / 2, 0)),
		Transparency = 1,
	})
	releaseAfter(item, duration + 0.05)
end

-- Yerde düz, sabit boyutlu disk (nokta veya hale): hold kadar durur, fade içinde söner.
local function groundDisc(
	center: Vector3,
	diameter: number,
	color: Color3,
	transparency: number,
	hold: number,
	fade: number
)
	local item = take("Cylinder")
	if item == nil then
		return
	end
	local part = item.Part
	part.Color = color
	part.Size = Vector3.new(0.1, diameter, diameter)
	part.CFrame = CFrame.new(center) * FLAT
	part.Transparency = transparency
	local token = item.Token
	task.delay(hold, function()
		if item.Token == token then
			tween(item, fade, { Transparency = 1 })
		end
	end)
	releaseAfter(item, hold + fade + 0.05)
end

-- Yerde küçük altıgen çerçeve (kolların üstündeki levhalar). angle: altıgenin dönüşü.
local function groundHex(center: Vector3, size: number, angle: number, hold: number, fade: number, grow: number)
	for i = 0, 5 do
		local a1 = angle + i * math.pi / 3
		local a2 = a1 + math.pi / 3
		groundBar(
			center + Vector3.new(math.sin(a1), 0, math.cos(a1)) * size,
			center + Vector3.new(math.sin(a2), 0, math.cos(a2)) * size,
			0.22,
			ICE,
			hold,
			fade,
			grow
		)
	end
end

-- Buz mührü (Osman'ın referans görseli): yerde parlayan kar tanesi. Altı ana kol (V dallı) ve
-- aralarında altı ince kol; her kolda altıgen levha, ucunda sap ve yuvarlak düğüm; ortada disk,
-- altta geniş mavi hale, etrafta yükselen ışık sütunları. Kollar merkezden dışa doğru uzar.
local function frostSigil(center: Vector3, radius: number, yaw: number)
	local c = center + Vector3.new(0, 0.18, 0)
	local hold, fade = 0.6, 0.5
	local hub = radius * 0.12
	groundDisc(center + Vector3.new(0, 0.08, 0), radius * 2.3, CYAN, 0.82, hold, fade + 0.2)
	ring(center, radius * 1.2, 0.9, DEEP, radius * 0.95, 0.55)
	for i = 0, 11 do
		local main = i % 2 == 0
		local angle = yaw + i * math.pi / 6
		local dir = Vector3.new(math.sin(angle), 0, math.cos(angle))
		local side = Vector3.new(dir.Z, 0, -dir.X)
		local reach = radius * (if main then 1 else 0.82)
		local plaque = reach * (if main then 0.72 else 0.66)
		local hexSize = radius * (if main then 0.09 else 0.075)
		groundBar(c + dir * hub, c + dir * (plaque - hexSize), if main then 0.42 else 0.26, ICE, hold, fade, 0.12)
		if main then
			for _, branch in { { 0.3, 0.2 }, { 0.48, 0.15 } } do
				local root = c + dir * radius * branch[1]
				local out = dir * radius * branch[2] * 0.75
				local wide = side * radius * branch[2] * 0.75
				groundBar(root, root + out + wide, 0.24, CYAN, hold, fade, 0.1)
				groundBar(root, root + out - wide, 0.24, CYAN, hold, fade, 0.1)
			end
		end
		groundHex(c + dir * plaque, hexSize, angle + math.pi / 6, hold, fade, 0.14)
		local knob = reach - radius * 0.05
		groundBar(c + dir * (plaque + hexSize), c + dir * knob, 0.2, ICE, hold, fade, 0.16)
		groundDisc(c + dir * (knob + radius * 0.04) + Vector3.new(0, 0.02, 0), radius * 0.09, ICE, 0.1, hold, fade)
	end
	groundDisc(c + Vector3.new(0, 0.02, 0), hub * 2.2, ICE, 0.35, hold, fade)
	for i = 0, 9 do
		local angle = yaw + i * math.pi / 5 + math.pi / 10
		local offset = radius * (0.5 + 0.45 * ((i % 3) / 2))
		lightPillar(center + Vector3.new(math.sin(angle), 0, math.cos(angle)) * offset, 5 + (i % 3) * 1.5, 0.8)
	end
end

-- Yerde koyu çatlaklar: merkezden rastgele açılarda, kırık iki parça.
local function cracks(center: Vector3, radius: number, count: number)
	for i = 1, count do
		local angle = (i / count) * math.pi * 2 + (math.random() - 0.5) * 0.5
		local dir = Vector3.new(math.sin(angle), 0, math.cos(angle))
		local side = Vector3.new(dir.Z, 0, -dir.X)
		local start = center + dir * (radius * 0.15)
		local bend = start + dir * radius * (0.3 + math.random() * 0.2) + side * (math.random() - 0.5) * 1.5
		local finish = bend + dir * radius * (0.25 + math.random() * 0.25) + side * (math.random() - 0.5) * 1.5
		groundBar(start, bend, 0.35, CRACK, 1.2, 0.8, 0.08)
		groundBar(bend, finish, 0.25, CRACK, 1.2, 0.8, 0.14)
	end
end

-- Öndeki koniye yayılan şok yayı: yay üzerinde bloklar yarıçapla birlikte açılır.
local function coneWave(origin: Vector3, yaw: number, reach: number, angleDeg: number)
	local pieces = 9
	local half = math.rad(angleDeg) / 2
	local y = origin.Y + 0.6
	for i = 0, pieces - 1 do
		local item = take("Block")
		if item == nil then
			return
		end
		local a = yaw + math.pi + (-half + (i + 0.5) * (2 * half / pieces)) -- yaw: model -Z'ye bakar
		local dir = Vector3.new(math.sin(a), 0, math.cos(a))
		local arc = 2 * half * reach / pieces
		local part = item.Part
		local p0 = Vector3.new(origin.X, y, origin.Z) + dir * 2
		local p1 = Vector3.new(origin.X, y, origin.Z) + dir * reach
		part.Color = if i % 2 == 0 then ICE else CYAN
		part.Size = Vector3.new(0.6, 1.6, 0.3)
		part.CFrame = CFrame.lookAt(p0, p0 + dir)
		part.Transparency = 0.1
		tween(
			item,
			0.32,
			{ CFrame = CFrame.lookAt(p1, p1 + dir), Size = Vector3.new(arc * 1.05, 0.5, 0.3), Transparency = 1 }
		)
		releaseAfter(item, 0.4)
	end
end

-- Öne fırlayan hayalet yumruk (yumruk yağmuru).
local function ghostFist(from: Vector3, dir: Vector3, distance: number)
	local item = take("Block")
	if item == nil then
		return
	end
	local part = item.Part
	part.Color = CYAN
	part.Size = Vector3.new(1.4, 1.4, 1.8)
	part.CFrame = CFrame.lookAt(from, from + dir)
	part.Transparency = 0.35
	local to = from + dir * distance
	tween(
		item,
		0.22,
		{ CFrame = CFrame.lookAt(to, to + dir), Size = Vector3.new(0.6, 0.6, 2.6), Transparency = 1 },
		Enum.EasingStyle.Quad
	)
	releaseAfter(item, 0.3)
end

-- Kemiğe göre konumlar -------------------------------------------------------------------------
local function fistOf(boss: BossHandle, side: string): Vector3?
	local bone = boss.Bone(side .. "Arm")
	if bone == nil then
		return nil
	end
	return (bone.TransformedWorldCFrame * CFrame.new(0, ARM_REACH, 0)).Position
end

local function forwardOf(yaw: number): Vector3
	return CFrame.Angles(0, yaw, 0).LookVector
end

-- Yumruklar arasında toplanan enerji (shockwave): yumrukları izler, sonra söner.
local function chargeBetweenFists(boss: BossHandle, duration: number)
	local item = take("Ball")
	if item == nil then
		return
	end
	local part = item.Part
	part.Color = ICE
	part.Transparency = 0.25
	part.Size = Vector3.one * 0.3
	local token = item.Token
	local started = os.clock()
	chargeIn.Enabled = true
	task.spawn(function()
		while item.Token == token and os.clock() - started < duration do
			local r, l = fistOf(boss, "Right"), fistOf(boss, "Left")
			if r == nil or l == nil then
				break
			end
			local u = (os.clock() - started) / duration
			local mid = (r + l) / 2 + Vector3.new(0, 0.6, 0)
			part.CFrame = CFrame.new(mid)
			part.Size = Vector3.one * (0.4 + 2.4 * u)
			chargeAnchor.CFrame = CFrame.new(mid)
			task.wait()
		end
		chargeIn.Enabled = false
		chargeAnchor.CFrame = PARK
		if item.Token == token then
			release(item)
		end
	end)
end

-- Saldırılar -------------------------------------------------------------------------------------
local function groundImpact(center: Vector3, radius: number, yaw: number, big: boolean)
	local g = groundAt(center)
	frostSigil(g, radius * 0.85, yaw)
	ring(g, radius, 0.45, CYAN)
	ring(g, radius * 0.6, 0.3, ICE)
	if big then
		cracks(g, radius * 0.7, 9)
	end
	flash(g + Vector3.new(0, 1.2, 0), if big then 7 else 5, 0.3)
	emitSparks(g + Vector3.new(0, 1, 0), if big then 45 else 30)
	emitDust(g + Vector3.new(0, 0.5, 0), if big then 30 else 20)
	lightBurst(g, radius, 0.5)
end

local function shockwave(boss: BossHandle, attack: Types.BossAttack)
	local telegraph = attack.Telegraph
	task.delay(math.max(telegraph * 0.35, 0), function()
		chargeBetweenFists(boss, telegraph * 0.65)
	end)
	task.delay(telegraph, function()
		local pos, yaw = boss.Pose()
		if pos == nil or yaw == nil then
			return
		end
		groundImpact(pos + forwardOf(yaw) * 1.2, attack.Range, yaw, false)
	end)
end

local COMBO_SIDES = { "Left", "Right", "Left" }

local function combo(boss: BossHandle, attack: Types.BossAttack)
	local hits = attack.Hits or 1
	local interval = attack.HitInterval or FOLLOW_UP
	for i = 1, hits do
		task.delay(attack.Telegraph + (i - 1) * interval, function()
			local pos, yaw = boss.Pose()
			if pos == nil or yaw == nil then
				return
			end
			local fist = fistOf(boss, COMBO_SIDES[(i - 1) % #COMBO_SIDES + 1])
			if fist then
				flash(fist, if i == hits then 3.4 else 2.6, 0.2)
				emitSparks(fist, 10)
			end
			coneWave(pos, yaw, attack.Range, attack.Angle or 90)
		end)
	end
end

local function dash(boss: BossHandle, attack: Types.BossAttack)
	local speed = attack.DashSpeed or 60
	local run = attack.Range / speed
	local hits = attack.Hits or 1
	local interval = attack.HitInterval or 0.5
	for h = 1, hits do
		local start = attack.Telegraph + (h - 1) * (run + interval)
		task.delay(start, function()
			local last: Vector3? = nil
			local t0 = os.clock()
			while os.clock() - t0 < run + 0.05 do
				local pos = boss.Pose()
				if pos == nil then
					return
				end
				local p = pos + Vector3.new(0, 3.4, 0)
				if last and (p - last).Magnitude > 1.2 then
					groundBar(last, p, 1.3, CYAN, 0.12, 0.35)
					groundBar(last - Vector3.new(0, 1.2, 0), p - Vector3.new(0, 1.2, 0), 0.6, ICE, 0.1, 0.3)
					last = p
				elseif last == nil then
					last = p
				end
				task.wait(0.03)
			end
			local fist = fistOf(boss, "Right")
			local pos, yaw = boss.Pose()
			if fist and pos and yaw then
				flash(fist, 4, 0.25)
				emitSparks(fist, 20)
				ring(groundAt(fist), 6, 0.3, ICE)
				coneWave(pos, yaw, 10, 60)
				lightBurst(fist, 14, 0.3)
			end
		end)
	end
end

local function fistBarrage(boss: BossHandle, attack: Types.BossAttack)
	local hits = attack.Hits or 1
	local interval = attack.HitInterval or FOLLOW_UP
	for i = 1, hits do
		task.delay(attack.Telegraph + (i - 1) * interval, function()
			local _, yaw = boss.Pose()
			local fist = fistOf(boss, if i % 2 == 1 then "Left" else "Right")
			if fist == nil or yaw == nil then
				return
			end
			flash(fist, 2.2, 0.15)
			local spread = (math.random() - 0.5) * math.rad(attack.Angle or 40) * 0.6
			ghostFist(fist, CFrame.Angles(0, yaw + spread, 0).LookVector, 9)
			if i % 3 == 0 then
				emitSparks(fist, 6)
			end
		end)
	end
end

local function leapSlam(boss: BossHandle, attack: Types.BossAttack)
	local leap = attack.LeapTime or 0.8
	task.delay(math.max(attack.Telegraph - leap, 0), function()
		local pos = boss.Pose()
		if pos == nil then
			return
		end
		local g = groundAt(pos)
		ring(g, 7, 0.35, DUST, 2)
		emitDust(g + Vector3.new(0, 0.5, 0), 18)
	end)
	task.delay(attack.Telegraph, function()
		local pos, yaw = boss.Pose()
		if pos == nil or yaw == nil then
			return
		end
		groundImpact(pos, attack.Width or 16, yaw, true)
		task.delay(0.12, function()
			ring(groundAt(pos), (attack.Width or 16) * 1.15, 0.55, DEEP, nil, 0.65)
		end)
	end)
end

local HANDLERS: { [string]: (BossHandle, Types.BossAttack) -> () } = {
	shockwave = shockwave,
	combo = combo,
	dash = dash,
	fist_barrage = fistBarrage,
	leap_slam = leapSlam,
}

function UpperMoonVFX.Init()
	if folder then
		return
	end
	local f = Instance.new("Folder")
	f.Name = "UpperMoonVFX"
	f.Parent = workspace
	folder = f
	for kind, size in POOL_SIZES do
		free[kind] = {}
		for _ = 1, size do
			table.insert(free[kind], newPooled(kind))
		end
	end
	lightAnchor = newAnchor("UMW_Light")
	light = Instance.new("PointLight")
	light.Color = CYAN
	light.Brightness = 0
	light.Shadows = false
	light.Parent = lightAnchor

	local attachment = Instance.new("Attachment")
	attachment.Parent = lightAnchor
	sparks = Instance.new("ParticleEmitter")
	sparks.Name = "Sparks"
	sparks.Enabled = false
	sparks.Color = ColorSequence.new(ICE, CYAN)
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
	sparks.Transparency = NumberSequence.new(0)
	sparks.Lifetime = NumberRange.new(0.25, 0.5)
	sparks.Speed = NumberRange.new(18, 34)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Drag = 4
	sparks.Acceleration = Vector3.new(0, -30, 0)
	sparks.Shape = Enum.ParticleEmitterShape.Sphere
	sparks.Parent = attachment

	dust = Instance.new("ParticleEmitter")
	dust.Name = "Dust"
	dust.Enabled = false
	dust.Color = ColorSequence.new(DUST)
	dust.LightEmission = 0
	dust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 4) })
	dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
	dust.Lifetime = NumberRange.new(0.6, 1)
	dust.Speed = NumberRange.new(10, 18)
	dust.SpreadAngle = Vector2.new(180, 8)
	dust.Drag = 5
	dust.Rotation = NumberRange.new(0, 360)
	dust.EmissionDirection = Enum.NormalId.Top
	dust.Shape = Enum.ParticleEmitterShape.Disc
	dust.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	dust.Parent = attachment

	chargeAnchor = newAnchor("UMW_Charge")
	local chargeAttachment = Instance.new("Attachment")
	chargeAttachment.Parent = chargeAnchor
	chargeIn = Instance.new("ParticleEmitter")
	chargeIn.Name = "ChargeIn"
	chargeIn.Enabled = false
	chargeIn.Color = ColorSequence.new(CYAN, ICE)
	chargeIn.LightEmission = 1
	chargeIn.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 0.45) })
	chargeIn.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0),
		NumberSequenceKeypoint.new(1, 0),
	})
	chargeIn.Lifetime = NumberRange.new(0.3)
	chargeIn.Rate = 60
	chargeIn.Speed = NumberRange.new(-14) -- içe doğru
	chargeIn.Shape = Enum.ParticleEmitterShape.Sphere
	chargeIn.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	chargeIn.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	chargeIn.Parent = chargeAttachment
	chargeAnchor.Size = Vector3.one * 8
end

function UpperMoonVFX.OnAction(
	boss: BossHandle,
	attackId: string,
	attack: Types.BossAttack?,
	_phase: number,
	_previousPhase: number?
)
	if folder == nil or attack == nil then
		return
	end
	local handler = HANDLERS[attackId]
	if handler then
		handler(boss, attack)
	end
end

return UpperMoonVFX
