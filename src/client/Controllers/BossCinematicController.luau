--!strict
-- Boss giriş ve ölüm sinematiği (sadece görsel). Sunucu (SwarmService) boss doğunca ve ölünce run'ı kısa
-- bir süre durdurur ve ReplicatedStorage "BossCinematic" = "tür:bossId:uid:x:y:z:başlangıç:süre:sıra" yazar.
-- Bütün istemciler aynı zaman çizelgesini sunucu saatine (workspace:GetServerTimeNow) göre oynar; sonradan
-- giren ya da geç alan oyuncu kaldığı yerden izler.
--
--   * Kamera: oyuncunun kamerasından bossun önüne alçak açıyla kayar, yavaşça döner ve yaklaşır, sonunda
--     oyuncunun kamerasına geri döner (CameraType Scriptable -> eski hâli).
--   * Ekran: sinema şeritleri, bossun adı (bossun rengiyle) ve alt yazı (Son Boss / Boss / Yenildi), beyaz
--     parlama; HUD sinematik boyunca gizlenir.
--   * Boss: girişte modelin "Intro" animasyonu, yoksa Config/BossCinematics IntroAnimation; ölümde
--     MobRenderer modelin hazır "Death" animasyonunu zaten oynatır. Diğer moblar donar.
--   * VFX: yerde genişleyen halka, ışık sütunu (giriş), kıvılcım ve toz patlaması, renk düzeltmesi, sarsıntı.
-- Bütün Instance'lar Init'te bir kez kurulur; sinematik sırasında yaratılmaz, kullanılmayınca PARK'ta bekler.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local SettingsStore = require(script.Parent.Parent.Util.SettingsStore)
local MobRenderer = require(script.Parent.MobRenderer)

local CINEMATICS = Config.BossCinematics
local localPlayer = Players.LocalPlayer

local BossCinematicController = {
	Name = "BossCinematicController",
}

-- Görsel sabitler (denge değil; süreler Config/BossCinematics).
local PARK = CFrame.new(0, 5000, 0)
local ROOT_HEIGHT = 3 -- sunucudaki mob Y'si zeminden bu kadar yukarıda (MobRenderer ile aynı)
local BAR_HEIGHT = 0.12 -- sinema şeridi (ekran yüksekliği oranı)
local EASE_IN = 0.14 -- sürenin bu kadarında kamera bossa kayar
local EASE_OUT = 0.16 -- sürenin son bu kadarında kamera oyuncuya döner
local IMPACT_INTRO = 0.3 -- giriş patlamasının anı (süre oranı)
local IMPACT_DEATH = 0.12
local SHAKE_TIME = 0.55
local SHAKE_POWER = 0.6 -- stud
local ORBIT_DEG = 28 -- tutuş boyunca kameranın boss etrafında döndüğü açı
local RENDER_NAME = "SwarmBossCinematic"

type Shot = {
	Kind: string,
	TypeId: string,
	Uid: number,
	Feet: Vector3, -- bossun ayak konumu
	Height: number, -- modelin boyu (stud)
	Start: number, -- sunucu saati
	Duration: number,
	Color: Color3,
	Dir: Vector3, -- bosstan kameraya (yatay birim)
	From: CFrame, -- oyuncunun kamerası (başlangıç ve dönüş)
	Impacted: boolean,
	Animated: boolean,
}

local camera: Camera = workspace.CurrentCamera
local active: Shot? = nil
local lastSeq = ""
local savedCameraType: Enum.CameraType = Enum.CameraType.Custom
local hudWasEnabled: boolean? = nil
local shakeStart = -math.huge

-- Init'te kurulanlar
local gui: ScreenGui
local topBar: Frame
local bottomBar: Frame
local flash: Frame
local titleLabel: TextLabel
local band: Frame
local bandColor: UIGradient
local subtitleLabel: TextLabel
local vfxFolder: Folder
local ring: Part
local pillar: Part
local burstPart: Part
local sparks: ParticleEmitter
local dust: ParticleEmitter
local grade: ColorCorrectionEffect

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end

local function smooth(x: number): number
	x = clamp01(x)
	return x * x * (3 - 2 * x)
end

local function makePart(name: string): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Shape = Enum.PartType.Cylinder
	part.Transparency = 1
	part.CFrame = PARK
	part.Parent = vfxFolder
	return part
end

local function makeLabel(name: string, size: number, y: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, y)
	label.Size = UDim2.fromScale(0.9, size)
	label.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.2
	label.TextTransparency = 1
	label.TextStrokeColor3 = Color3.new(0, 0, 0)
	label.Parent = gui
	return label
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "BossCinematicGui"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 50
	gui.Enabled = false

	local function bar(name: string, anchorY: number): Frame
		local frame = Instance.new("Frame")
		frame.Name = name
		frame.BorderSizePixel = 0
		frame.BackgroundColor3 = Color3.new(0, 0, 0)
		frame.AnchorPoint = Vector2.new(0, anchorY)
		frame.Position = UDim2.fromScale(0, anchorY)
		frame.Size = UDim2.fromScale(1, 0)
		frame.Parent = gui
		return frame
	end
	topBar = bar("TopBarFrame", 0)
	bottomBar = bar("BottomBarFrame", 1)

	flash = Instance.new("Frame")
	flash.Name = "FlashFrame"
	flash.BorderSizePixel = 0
	flash.BackgroundColor3 = Color3.new(1, 1, 1)
	flash.BackgroundTransparency = 1
	flash.Size = UDim2.fromScale(1, 1)
	flash.ZIndex = 0
	flash.Parent = gui

	titleLabel = makeLabel("TitleLabel", 0.1, 0.8)
	subtitleLabel = makeLabel("SubtitleLabel", 0.045, 0.695)
	-- İsmin arkasında boss renginde eğik şerit.
	band = Instance.new("Frame")
	band.Name = "BandFrame"
	band.AnchorPoint = Vector2.new(0.5, 0.5)
	band.BackgroundColor3 = Color3.new(1, 1, 1)
	band.BorderSizePixel = 0
	band.Position = UDim2.fromScale(0.5, 0.8)
	band.Rotation = -2
	band.Size = UDim2.fromScale(0, 0.13)
	band.ZIndex = 0
	bandColor = Instance.new("UIGradient")
	bandColor.Rotation = 90
	bandColor.Parent = band
	local edge = Instance.new("UIStroke")
	edge.Color = Color3.fromRGB(18, 10, 44)
	edge.Thickness = 5
	edge.Parent = band
	band.Parent = gui
	gui.Parent = localPlayer:WaitForChild("PlayerGui")

	local folder = Instance.new("Folder")
	folder.Name = "BossCinematicVFX"
	folder.Parent = workspace
	vfxFolder = folder
	ring = makePart("Ring")
	pillar = makePart("Pillar")

	burstPart = Instance.new("Part")
	burstPart.Name = "Burst"
	burstPart.Anchored = true
	burstPart.CanCollide = false
	burstPart.CanQuery = false
	burstPart.CanTouch = false
	burstPart.Transparency = 1
	burstPart.Size = Vector3.new(1, 1, 1)
	burstPart.CFrame = PARK
	burstPart.Parent = folder

	sparks = Instance.new("ParticleEmitter")
	sparks.Name = "Sparks"
	sparks.Enabled = false
	sparks.Rate = 0
	sparks.Lifetime = NumberRange.new(0.5, 1.1)
	sparks.Speed = NumberRange.new(25, 55)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Drag = 3
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0) })
	sparks.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	sparks.Parent = burstPart

	dust = Instance.new("ParticleEmitter")
	dust.Name = "Dust"
	dust.Enabled = false
	dust.Rate = 0
	dust.Texture = "rbxasset://textures/particles/smoke_main.dds"
	dust.Lifetime = NumberRange.new(1, 1.8)
	dust.Speed = NumberRange.new(12, 22)
	dust.SpreadAngle = Vector2.new(180, 8)
	dust.Drag = 2.5
	dust.Rotation = NumberRange.new(0, 360)
	dust.RotSpeed = NumberRange.new(-40, 40)
	dust.Color = ColorSequence.new(Color3.fromRGB(70, 60, 60))
	dust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 4), NumberSequenceKeypoint.new(1, 11) })
	dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	dust.Parent = burstPart

	grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "BossCinematicGrade"
	grade.Enabled = false
	grade.Parent = Lighting
end

local function setHud(visible: boolean)
	local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
	local hud = playerGui and playerGui:FindFirstChild("HudGui")
	if not (hud and hud:IsA("ScreenGui")) then
		return
	end
	if not visible then
		hudWasEnabled = hud.Enabled
		hud.Enabled = false
	elseif hudWasEnabled ~= nil then
		hud.Enabled = hudWasEnabled
		hudWasEnabled = nil
	end
end

local function parkVfx()
	ring.CFrame = PARK
	ring.Transparency = 1
	pillar.CFrame = PARK
	pillar.Transparency = 1
	burstPart.CFrame = PARK
	grade.Enabled = false
end

local function finish()
	if active == nil then
		return
	end
	active = nil
	RunService:UnbindFromRenderStep(RENDER_NAME)
	camera.CameraType = savedCameraType
	gui.Enabled = false
	setHud(true)
	parkVfx()
	MobRenderer:SetWorldFrozen(false)
end

-- Kameranın tutuş (orta kısım) konumu: bossun önünde alçak açı, k = 0..1 boyunca döner ve yaklaşır.
local function holdCFrame(shot: Shot, k: number): CFrame
	local h = shot.Height
	local angle = math.rad(ORBIT_DEG) * (k - 0.5)
	local dir = CFrame.Angles(0, angle, 0):VectorToWorldSpace(shot.Dir)
	local isDeath = shot.Kind == "Death"
	local distance = (h * 1.5 + 10) * (if isDeath then 1.05 + 0.2 * k else 1.15 - 0.2 * k)
	local eye = shot.Feet + dir * distance + Vector3.new(0, h * (if isDeath then 0.55 else 0.3) + 2, 0)
	local target = shot.Feet + Vector3.new(0, h * (if isDeath then 0.35 else 0.6), 0)
	return CFrame.lookAt(eye, target)
end

local function impact(shot: Shot)
	shot.Impacted = true
	shakeStart = os.clock()
	burstPart.CFrame = CFrame.new(shot.Feet + Vector3.new(0, 1, 0))
	sparks.Color = ColorSequence.new(shot.Color, Color3.new(1, 1, 1))
	sparks:Emit(if shot.Kind == "Death" then 60 else 40)
	dust:Emit(if shot.Kind == "Death" then 18 else 26)
end

local function step()
	local shot = active
	if shot == nil then
		return
	end
	local t = workspace:GetServerTimeNow() - shot.Start
	local d = shot.Duration
	if t >= d then
		finish()
		return
	end
	local p = clamp01(t / d)
	local isDeath = shot.Kind == "Death"

	-- Boss animasyonu (giriş): boss çizilene kadar ilk saniyede yeniden denenir.
	if not isDeath and not shot.Animated and t >= d * 0.08 then
		local entry = CINEMATICS.Bosses[shot.TypeId]
		local fallback = entry and entry.IntroAnimation
		local names = if fallback then { "Intro", fallback } else { "Intro" }
		shot.Animated = MobRenderer:PlayBossAnimation(shot.Uid, names) or t > d * 0.4
	end
	if not shot.Impacted and p >= (if isDeath then IMPACT_DEATH else IMPACT_INTRO) then
		impact(shot)
	end

	-- Kamera: giriş -> tutuş -> dönüş.
	local holdK = clamp01((p - EASE_IN) / (1 - EASE_IN - EASE_OUT))
	local hold = holdCFrame(shot, holdK)
	local cf: CFrame
	if p < EASE_IN then
		cf = shot.From:Lerp(holdCFrame(shot, 0), smooth(p / EASE_IN))
	elseif p > 1 - EASE_OUT then
		cf = hold:Lerp(shot.From, smooth((p - (1 - EASE_OUT)) / EASE_OUT))
	else
		cf = hold
	end
	local shakeT = (os.clock() - shakeStart) / SHAKE_TIME
	if shakeT < 1 and SettingsStore.IsOn("ScreenShake") then
		local power = SHAKE_POWER * (1 - shakeT) * (if isDeath then 1.3 else 1)
		local sx = math.random() * 2 - 1
		local sy = math.random() * 2 - 1
		local sz = math.random() * 2 - 1
		cf += Vector3.new(sx, sy, sz) * power
	end
	camera.CFrame = cf

	-- Ekran: şeritler ve yazılar baştan girer, sondan çıkar.
	local show = smooth(math.min(p / 0.1, (1 - p) / 0.12))
	topBar.Size = UDim2.fromScale(1, BAR_HEIGHT * show)
	bottomBar.Size = UDim2.fromScale(1, BAR_HEIGHT * show)
	local textIn = clamp01((p - (if isDeath then 0.15 else 0.32)) / 0.12)
	local textAlpha = math.min(textIn, smooth((1 - p) / 0.14))
	titleLabel.TextTransparency = 1 - textAlpha
	titleLabel.TextStrokeTransparency = 1 - textAlpha * 0.8
	subtitleLabel.TextTransparency = 1 - textAlpha
	subtitleLabel.TextStrokeTransparency = 1 - textAlpha * 0.8
	band.Size = UDim2.fromScale(1.2 * smooth(textIn) * smooth((1 - p) / 0.14), 0.13)
	band.Visible = textAlpha > 0
	-- Yazı içeri girerken hafifçe büyür.
	titleLabel.Size = UDim2.fromScale(0.9, 0.1 * (0.85 + 0.15 * smooth(textIn)))

	-- VFX: patlamadan sonra genişleyen halka; girişte yükselen ışık sütunu; parlama; renk düzeltmesi.
	local impactAt = if isDeath then IMPACT_DEATH else IMPACT_INTRO
	local q = clamp01((p - impactAt) / 0.35)
	if shot.Impacted and q < 1 then
		local diameter = 4 + shot.Height * (if isDeath then 6 else 4.5) * smooth(q)
		ring.Size = Vector3.new(0.6, diameter, diameter)
		ring.CFrame = CFrame.new(shot.Feet + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		ring.Transparency = 0.15 + 0.85 * q
	else
		ring.CFrame = PARK
	end
	if not isDeath then
		local rise = clamp01((p - (impactAt - 0.08)) / 0.5)
		if rise > 0 and rise < 1 then
			local width = shot.Height * 0.9 * (1 - rise) + 1
			pillar.Size = Vector3.new(80, width, width)
			pillar.CFrame = CFrame.new(shot.Feet + Vector3.new(0, 40, 0)) * CFrame.Angles(0, 0, math.pi / 2)
			pillar.Transparency = 0.35 + 0.65 * rise
		else
			pillar.CFrame = PARK
		end
	end
	local flashAlpha = if shot.Impacted and SettingsStore.IsOn("ScreenShake")
		then 1 - clamp01((p - impactAt) / 0.08)
		else 0
	flash.BackgroundTransparency = 1 - flashAlpha * (if isDeath then 0.7 else 0.45)
	local gradeAlpha = math.min(clamp01(p / 0.12), clamp01((1 - p) / 0.15))
	grade.Contrast = 0.25 * gradeAlpha
	grade.Saturation = (if isDeath then -0.7 else 0.15) * gradeAlpha
	grade.TintColor = Color3.new(1, 1, 1):Lerp(shot.Color, if isDeath then 0 else 0.18 * gradeAlpha)
end

local function onCinematic()
	local value = ReplicatedStorage:GetAttribute("BossCinematic")
	if type(value) ~= "string" or value == "" then
		finish()
		return
	end
	local kind, typeId, uidText, xText, yText, zText, startText, durationText, seq =
		string.match(value, "^(%a+):([%w_]+):(%d+):([%-%d%.]+):([%-%d%.]+):([%-%d%.]+):([%d%.]+):([%d%.]+):(%d+)$")
	local uid, x, y, z = tonumber(uidText), tonumber(xText), tonumber(yText), tonumber(zText)
	local start, duration = tonumber(startText), tonumber(durationText)
	if kind == nil or uid == nil or x == nil or y == nil or z == nil or start == nil or duration == nil then
		return
	end
	if seq == lastSeq then
		return
	end
	lastSeq = seq :: string
	local boss = Config.Bosses[typeId :: string]
	if boss == nil or workspace:GetServerTimeNow() - start >= duration then
		return -- bilinmeyen boss ya da sinematik çoktan bitti (oyuncu sonradan girdi)
	end
	finish() -- önceki yarım kaldıysa

	local feet = Vector3.new(x, y - ROOT_HEIGHT, z)
	local pose = MobRenderer:GetBossPose(uid)
	if pose then
		feet = pose
	end
	-- Kamera bossun oyuncuya bakan tarafından girer (oyuncu yoksa bossun baktığı yön).
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local dir = Vector3.new(0, 0, 1)
	if root and root:IsA("BasePart") then
		local delta = root.Position - feet
		delta = Vector3.new(delta.X, 0, delta.Z)
		if delta.Magnitude > 0.5 then
			dir = delta.Unit
		end
	else
		local _, yaw = MobRenderer:GetBossPose(uid)
		if yaw then
			dir = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
		end
	end
	local entry = CINEMATICS.Bosses[typeId :: string]
	local color = entry and entry.Color or CINEMATICS.DefaultColor
	local shot: Shot = {
		Kind = kind :: string,
		TypeId = typeId :: string,
		Uid = uid,
		Feet = feet,
		Height = math.max(MobRenderer:GetHeadOffset(typeId :: string) + ROOT_HEIGHT, 4),
		Start = start,
		Duration = duration,
		Color = color,
		Dir = dir,
		From = camera.CFrame,
		Impacted = false,
		Animated = false,
	}
	active = shot

	titleLabel.Text = Text.Upper(Text.Get(boss.DisplayNameKey))
	titleLabel.TextColor3 = Color3.new(1, 1, 1)
	bandColor.Color =
		ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.2), color:Lerp(Color3.fromRGB(18, 10, 44), 0.35))
	local subtitleKey = if kind == "Death"
		then "UI.Boss.CinematicDefeated"
		elseif boss.Kind == "MainBoss" then "UI.Boss.CinematicMain"
		else "UI.Boss.CinematicMid"
	subtitleLabel.Text = Text.Upper(Text.Get(subtitleKey))
	subtitleLabel.TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.6) -- koyu boss renginde de okunsun
	ring.Color = color
	pillar.Color = color
	grade.Enabled = true
	gui.Enabled = true
	setHud(false)
	MobRenderer:SetWorldFrozen(true)

	savedCameraType = if camera.CameraType == Enum.CameraType.Scriptable
		then Enum.CameraType.Custom
		else camera.CameraType
	camera.CameraType = Enum.CameraType.Scriptable
	RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 1, step)
end

function BossCinematicController:Init()
	build()
end

function BossCinematicController:Start()
	ReplicatedStorage:GetAttributeChangedSignal("BossCinematic"):Connect(onCinematic)
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		camera = workspace.CurrentCamera
	end)
	onCinematic() -- sonradan giren oyuncu: süren sinematiğe katılır
end

return BossCinematicController
