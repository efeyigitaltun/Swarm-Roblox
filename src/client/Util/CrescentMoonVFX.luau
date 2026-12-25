--!strict
-- The Demon of the Crescent Moon görsel efektleri (sadece istemci, hasar yok).
-- MobRenderer, sunucunun "BossAction" niteliğiyle gelen her saldırıda ve faz değişiminde OnAction'ı çağırır.
--
-- Her saldırı bir zaman çizelgesidir: kurulma (kılıçta toplanan ışık, uçta parıltı), vuruş (kılıcın geçtiği yolda
-- hilal kesik, şok halkası, hilal parçaları) ve iz (yerde yarık, toz, taş). Anlar Config'teki saldırı
-- değerlerinden hesaplanıp sunucunun tick'ine yuvarlanır (BossRunner ile aynı an). Saat run duraklayınca durur.
--
-- Çizim parçaları Init'te havuza alınır; oyun sırasında Instance yaratılmaz (kılıcın parlaması model
-- kopyası başına bir kez, ilk saldırıda kurulur):
--   * flat:  bir görseli istenen düzlemde ve boyda çizen Beam (TEXTURES; kaynaklar art/efektler/crescent_moon).
--   * solid: neon hilal ve taş parçaları.
--   * emit:  parçacıklar (hilal parçası, kıvılcım, toz, parlama).
-- Görseller yüklenemezse flat'ler hiç çizilmez (dokusuz Beam düz renkli bir şerittir); kalan parçalar yeter.
local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local ProjectileProtocol = require(ReplicatedStorage.Shared.Net.ProjectileProtocol)
local Types = require(ReplicatedStorage.Shared.Types)
local ModelTemplate = require(script.Parent.ModelTemplate)
local TelegraphRenderer = require(script.Parent.TelegraphRenderer)

-- Bossun o anki görünümü: ayak konumu ve yönü (yaw), kılıç kemiği. Boss görünmüyorsa nil.
export type BossHandle = {
	Uid: number,
	Pose: () -> (Vector3?, number?),
	Sword: () -> Bone?,
	Bone: (name: string) -> Bone?,
}

-- Hidora Games grubuna yüklü görseller.
local TEXTURES: { [string]: string } = {
	arc = "rbxassetid://75305513259749", -- kesik hilali: baş görselin sağında, kesik saat yönünün tersine gider
	crack = "rbxassetid://107182998451728", -- yere iniş yarıkları
	sigil = "rbxassetid://76576826729687", -- ay mührü
	ring = "rbxassetid://114185397914290", -- şok halkası
	wake = "rbxassetid://102626502895876", -- önü parlak yay, arkası ışık telleri (atılma; uçan hilal modellerinde de)
	scar = "rbxassetid://119504813371236", -- yerdeki kesik (4:1)
	streak = "rbxassetid://110029268695032", -- ince ışık çizgisi (8:1)
	shard = "rbxassetid://138564107608512", -- parçacık: küçük hilal
	flare = "rbxassetid://75841922763782", -- parçacık: parıltı
	glow = "rbxassetid://75983865286712", -- parçacık: yumuşak parlama (beyaz)
}
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local WHITE = Color3.fromRGB(255, 250, 255)
local MOON = Color3.fromRGB(232, 216, 255)
local LAVENDER = Color3.fromRGB(190, 150, 255)
local VIOLET = Color3.fromRGB(122, 62, 240)
local STONE = Color3.fromRGB(58, 50, 66)

local PARK = CFrame.new(0, 5300, 0)
local UP = Vector3.yAxis
local FORWARD = Vector3.new(0, 0, -1)

local SCALE = Config.Swarm.BossModelScale -- animasyon ve kılıç da bu ölçekle büyür
local TICK = 1 / Config.Swarm.TickRate
local FOLLOW_UP = 0.35 -- HitInterval yoksa (BossRunner ile aynı varsayılan)
local LEAD = 0.04 -- hilal, bıçak öne gelmeden bu kadar önce açılmaya başlar
local SWEEP_FROM, SWEEP_TO = -80, 106 -- hilalin başının gittiği açılar (derece; 0 bossun önü)
local SWEEP_POWER = 4 -- hilal hızlı girer, bu üsle yavaşlar
local MOVE_LAG = TICK -- istemci konumu bir snapshot boyunca kaydırır: görünen atılma bu kadar geç

-- Bıçak kemiğin +Y'si boyunca uzanır (model biriminde uca uzaklık; faz 2'nin kılıcı daha uzun).
local BLADE_LENGTH = { 9.2, 12 }
local BLADE_REACH = { 18.5, 22 } -- savrulan ucun bosstan uzaklığı (stud)
local ARC_EDGE = 0.93 -- arc görselinde hilalin dış kenarı (yarı boya oran)
local ARC_GROW = 1.07 -- hilal sönerken bu kata kadar büyür
local ARC_CLEARANCE = 0.8 -- yatık hilalin en alçak kenarı yerden en az bu kadar yukarıda (stud)
local DASH_FRONT = 10 -- atılmada ışık yayının önü bossun bu kadar önünde (stud)
local GROUND_LIFT = 0.45 -- yerdeki görseller zeminin bu kadar üstünde (saldırı uyarısının da üstünde)

local RAY_UP = 6
local RAY_DOWN = 40
local TELEGRAPH_MEMORY = 1 -- sn; uyarılar bu kadar saklanır (saldırı haberi uyarıdan sonra gelebilir)

local FLAT_POOL: { [string]: number } = { arc = 14, ring = 7, wake = 4, streak = 8, scar = 8, crack = 3, sigil = 4 }
local SOLID_POOL: { [string]: number } = { Crescent = 34, Rock = 16 }
local EMITTER_POOL: { [string]: number } = { shard = 5, spark = 2, dust = 6, flash = 2, flare = 2 }
local LIGHT_POOL = 3
local MAX_LIGHT_RANGE = 24
local FADE_STEPS = 32 -- görünürlük bu kadar basamakla yazılır (her karede yeni NumberSequence yaratılmaz)
-- Bu görseller söndükçe mora döner (beyaz kenar koyu zeminde griye kaçmasın).
local FADE_COLOR = Color3.fromRGB(140, 84, 255)
local TINTED: { [string]: boolean } = { arc = true, ring = true, wake = true, streak = true }

type FlatUpdate = (k: number, age: number) -> (CFrame?, number, number, number)
type SolidUpdate = (k: number, age: number) -> (CFrame?, Vector3, number, Color3)

type Flat = {
	Kind: string,
	Part: BasePart,
	Beam: Beam,
	A0: Attachment,
	A1: Attachment,
	Start: number,
	Life: number,
	Update: FlatUpdate,
	Width: number,
	Length: number,
	Step: number,
}

type Solid = {
	Kind: string,
	Part: BasePart,
	Start: number,
	Life: number,
	Update: SolidUpdate,
}

type Lamp = { Part: BasePart, Light: PointLight, Start: number, Life: number, Power: number }

type Emitter = { Part: BasePart, Item: ParticleEmitter }

type Sword = {
	Bone: Bone,
	Length: number, -- stud
	Glow: Beam,
	GlowFrom: number,
	GlowTo: number,
	GlowPower: number,
	Step: number,
}

-- Süren saldırı. Aynı bossun yeni saldırısı öncekinin kalan olaylarını düşürür (Alive = false).
type Cast = {
	Boss: BossHandle,
	Phase: number,
	Start: number,
	Alive: boolean,
}

type Event = { At: number, Cast: Cast, Run: () -> () }
type Follower = { From: number, To: number, Cast: Cast, Run: (k: number) -> (), Done: (() -> ())? }
type Warning = { Time: number, Shape: number, Origin: Vector3, Length: number, Dir: Vector3, Width: number }
type Slash = { Plane: CFrame } -- kesiğin düzlemi (boss uzayı): X öne bakar, Y düzlemin normali

local CrescentMoonVFX = {}

local folder: Folder? = nil
local now = 0 -- duraklamada duran görsel saat
local paused = false
local gain = 0 -- haritanın pozlamasına göre parlaklık (refreshGain; yüksek pozlamada mor beyaza dönmesin)

local loaded: { [string]: boolean } = {} -- görsel adı -> indirildi
local fades: { [number]: NumberSequence } = {}
local tints: { [number]: ColorSequence } = {}
local freeFlats: { [string]: { Flat } } = {}
local freeSolids: { [string]: { Solid } } = {}
local flats: { Flat } = {}
local solids: { Solid } = {}
local lamps: { Lamp } = {}
local lampCursor = 0
local emitters: { [string]: { Emitter } } = {}
local emitterCursor: { [string]: number } = {}
local swords: { [Bone]: Sword } = {}
local casts: { [number]: Cast } = {} -- boss uid -> süren saldırı
local events: { Event } = {}
local followers: { Follower } = {}
local warnings: { Warning } = {}
local moteAnchor: BasePart
local motes: ParticleEmitter
local auraAnchor: BasePart
local aura: ParticleEmitter
local auraBoss: BossHandle? = nil

local crescentTemplate: BasePart? = nil
local crescentOffset = CFrame.identity
local crescentSize = Vector3.new(9.85, 0.4, 4.13)

-- Yardımcılar ------------------------------------------------------------------------------------
local function lerp(a: number, b: number, k: number): number
	return a + (b - a) * k
end

-- Hızlı başlar, yavaşlayarak biter.
local function easeOut(k: number, power: number?): number
	return 1 - (1 - math.clamp(k, 0, 1)) ^ (power or 2)
end

-- Görünürlük: ilk `inPart`'ta açılır, `outFrom`'dan sonra söner (ömre oran).
local function envelope(k: number, inPart: number, outFrom: number): number
	local rise = if inPart > 0 then math.min(k / inPart, 1) else 1
	local fall = if k > outFrom then 1 - (k - outFrom) / (1 - outFrom) else 1
	return rise * fall
end

local function randomIn(a: number, b: number): number
	return a + (b - a) * math.random()
end

-- Sunucuda t süresinin dolduğu tick (BossRunner). Tam tick'e denk gelen süre, sunucu saatindeki yuvarlama farkı
-- yüzünden bir sonraki tick'te dolar.
local function ticks(t: number): number
	return (math.floor(t / TICK + 1e-3) + 1) * TICK
end

-- Atılmanın sürdüğü zaman (BossRunner her tick DashSpeed kadar ilerletir).
local function dashTime(attack: Types.BossAttack): number
	return math.ceil(attack.Range / math.max(attack.DashSpeed or 70, 1) / TICK - 1e-3) * TICK
end

-- Saldırının vuruş anları (saldırı başından sn).
local function hitTimes(attack: Types.BossAttack): { number }
	local first, interval = ticks(attack.Telegraph), ticks(attack.HitInterval or FOLLOW_UP)
	local times = {}
	for i = 1, attack.Hits or 1 do
		times[i] = first + (i - 1) * interval
	end
	return times
end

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
	local hit = workspace:Raycast(position + UP * RAY_UP, UP * -(RAY_UP + RAY_DOWN), rayParams)
	return if hit then hit.Position else position
end

-- Havuzlar -----------------------------------------------------------------------------------------
local function newAnchor(name: string): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Size = Vector3.one
	ModelTemplate.QuietPart(part)
	part.Anchored = true
	part.Transparency = 1
	part.CFrame = PARK
	part.Parent = folder
	return part
end

-- Beam'de görselin üstü Attachment0'a, sağı attachment'ların -Y'sine gelir (Studio'da ölçüldü). Bu yerleşimle
-- görsel, parçanın XZ düzleminde yatar: sağı +X, üstü -Z.
local function newFlat(kind: string): Flat
	local part = newAnchor(kind)
	local a0 = Instance.new("Attachment")
	a0.CFrame = CFrame.fromMatrix(Vector3.zero, Vector3.zAxis, -Vector3.xAxis)
	a0.Parent = part
	local a1 = Instance.new("Attachment")
	a1.CFrame = a0.CFrame
	a1.Parent = part
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a0, a1
	beam.FaceCamera = false
	beam.Segments = 1
	beam.CurveSize0, beam.CurveSize1 = 0, 0
	beam.Texture = TEXTURES[kind]
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureLength = 1
	beam.TextureSpeed = 0
	beam.LightInfluence = 0
	-- Yerdeki yarıkların içi koyu kalsın diye daha az toplamalı.
	beam.LightEmission = if kind == "crack" or kind == "scar" then 0.25 elseif kind == "arc" then 0.55 else 0.85
	beam.Enabled = false
	beam.Parent = part
	return {
		Kind = kind,
		Part = part,
		Beam = beam,
		A0 = a0,
		A1 = a1,
		Start = 0,
		Life = 0,
		Update = function()
			return nil, 0, 0, 0
		end,
		Width = 0,
		Length = 0,
		Step = -1,
	}
end

local function flat(kind: string, life: number, update: FlatUpdate)
	if not loaded[kind] then
		return
	end
	local item = table.remove(freeFlats[kind])
	if item == nil then
		return -- havuz boş: efektin bu katı çizilmez
	end
	item.Start, item.Life, item.Update = now, life, update
	item.Width, item.Length, item.Step = 0, 0, -1
	item.Beam.Brightness = (if kind == "arc" then 1.35 else 1.15) * gain
	table.insert(flats, item)
end

local function newSolid(kind: string): Solid
	local part: BasePart
	if kind == "Crescent" and crescentTemplate then
		part = crescentTemplate:Clone()
	else
		local block = Instance.new("Part")
		block.Size = if kind == "Crescent" then crescentSize else Vector3.one
		part = block
	end
	part.Name = kind
	part.Material = if kind == "Crescent" then Enum.Material.Neon else Enum.Material.Slate
	ModelTemplate.QuietPart(part)
	part.Anchored = true
	part.Transparency = 1
	part.CFrame = PARK
	part.Parent = folder
	return {
		Kind = kind,
		Part = part,
		Start = 0,
		Life = 0,
		Update = function()
			return nil, Vector3.one, 1, WHITE
		end,
	}
end

local function solid(kind: string, life: number, update: SolidUpdate)
	local item = table.remove(freeSolids[kind])
	if item == nil then
		return
	end
	item.Start, item.Life, item.Update = now, life, update
	table.insert(solids, item)
end

local function newEmitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Rate = 0
	e.EmissionDirection = Enum.NormalId.Front
	e.LightInfluence = 0
	for key, value in props do
		(e :: any)[key] = value
	end
	e.Parent = parent
	return e
end

local function keys(...: number): NumberSequence
	local list = { ... }
	local points = {}
	for i = 1, #list, 2 do
		table.insert(points, NumberSequenceKeypoint.new(list[i], list[i + 1]))
	end
	return NumberSequence.new(points)
end

local EMITTERS: { [string]: { [string]: any } } = {
	-- Küçük hilaller: kesikten savrulur, dönerek söner.
	shard = {
		Texture = TEXTURES.shard,
		Color = ColorSequence.new(WHITE, VIOLET),
		Size = keys(0, 0.5, 0.15, 1.9, 1, 0),
		Transparency = keys(0, 0, 0.7, 0.15, 1, 1),
		Lifetime = NumberRange.new(0.32, 0.68),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-420, 420),
		SpreadAngle = Vector2.new(22, 22),
		Drag = 3.5,
		LightEmission = 0.8,
	},
	spark = {
		Texture = TEXTURES.glow,
		Color = ColorSequence.new(MOON, VIOLET),
		Size = keys(0, 0.75, 1, 0),
		Transparency = keys(0, 0, 1, 0.4),
		Lifetime = NumberRange.new(0.35, 0.8),
		SpreadAngle = Vector2.new(55, 55),
		Drag = 2.5,
		Acceleration = Vector3.new(0, -34, 0),
		LightEmission = 1,
	},
	dust = {
		Texture = SMOKE,
		Color = ColorSequence.new(Color3.fromRGB(116, 98, 140), Color3.fromRGB(62, 52, 78)),
		Size = keys(0, 1.6, 0.35, 5, 1, 7.5),
		Transparency = keys(0, 0.45, 0.4, 0.68, 1, 1),
		Lifetime = NumberRange.new(0.6, 1.15),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-45, 45),
		SpreadAngle = Vector2.new(24, 24),
		Drag = 4,
		LightEmission = 0.1,
	},
	-- Vuruş anında bir an yanan geniş parlama.
	flash = {
		Texture = TEXTURES.glow,
		Color = ColorSequence.new(MOON, VIOLET),
		Size = keys(0, 7, 0.35, 15, 1, 19),
		Transparency = keys(0, 0.25, 0.4, 0.6, 1, 1),
		Lifetime = NumberRange.new(0.2, 0.2),
		Speed = NumberRange.new(0, 0),
		LightEmission = 1,
		ZOffset = 4, -- bossun gövdesinin önünde
	},
	-- Kılıcın ucunda beliren yıldız.
	flare = {
		Texture = TEXTURES.flare,
		Color = ColorSequence.new(WHITE),
		Size = keys(0, 1, 0.3, 9, 1, 0),
		Transparency = keys(0, 0, 0.6, 0.1, 1, 1),
		Lifetime = NumberRange.new(0.24, 0.24),
		Rotation = NumberRange.new(-12, 12),
		RotSpeed = NumberRange.new(60, 90),
		Speed = NumberRange.new(0, 0),
		LightEmission = 1,
		ZOffset = 2,
	},
}

-- `cf`'nin baktığı yöne `count` parçacık; hız verilirse %55-%100'ü arasında.
local function emit(kind: string, cf: CFrame, count: number, speed: number?)
	local list = emitters[kind]
	local index = emitterCursor[kind] % #list + 1
	emitterCursor[kind] = index
	local e = list[index]
	e.Part.CFrame = cf
	if speed then
		e.Item.Speed = NumberRange.new(speed * 0.55, speed)
	end
	e.Item:Emit(count)
end

-- Kısa ışık patlaması (en fazla LIGHT_POOL ışık; en eskisi yeniden kullanılır).
local function lamp(position: Vector3, range: number, power: number, life: number)
	lampCursor = lampCursor % #lamps + 1
	local item = lamps[lampCursor]
	item.Part.CFrame = CFrame.new(position)
	item.Light.Range = math.min(range, MAX_LIGHT_RANGE)
	item.Start, item.Life, item.Power = now, life, power
end

-- Zaman çizelgesi ----------------------------------------------------------------------------------
local function at(cast: Cast, delay: number, run: () -> ())
	table.insert(events, { At = cast.Start + delay, Cast = cast, Run = run })
end

-- Şu andan `delay` sn sonra.
local function after(cast: Cast, delay: number, run: () -> ())
	table.insert(events, { At = now + delay, Cast = cast, Run = run })
end

-- [from, to] arasında her karede çalışır (k: 0..1); bitince ya da saldırı kesilince done.
local function follow(cast: Cast, from: number, to: number, run: (k: number) -> (), done: (() -> ())?)
	table.insert(followers, { From = cast.Start + from, To = cast.Start + to, Cast = cast, Run = run, Done = done })
end

-- Bossun ayağındaki, baktığı yöne dönük eksen (−Z ön). Boss görünmüyorsa nil.
local function frameOf(cast: Cast): CFrame?
	local position, yaw = cast.Boss.Pose()
	if position == nil or yaw == nil then
		return nil
	end
	return CFrame.new(position) * CFrame.Angles(0, yaw, 0)
end

-- Kılıç ---------------------------------------------------------------------------------------------
local function swordOf(boss: BossHandle): Sword?
	local bone = boss.Sword()
	if bone == nil then
		return nil
	end
	local existing = swords[bone]
	if existing then
		return existing
	end
	local part = bone:FindFirstAncestorWhichIsA("BasePart")
	if part == nil then
		return nil
	end
	local length = BLADE_LENGTH[if part.Name == "Phase2" then 2 else 1] * SCALE
	local function point(name: string, share: number): Bone
		local b = Instance.new("Bone")
		b.Name = name
		b.Position = Vector3.new(0, length * share, 0)
		b.Parent = bone
		return b
	end
	local base, tip = point("VFX_Base", 0.14), point("VFX_Tip", 1)
	-- Kurulurken bıçağı saran parlama (kameraya döner, iki ucu yumuşak).
	local glow = Instance.new("Beam")
	glow.Name = "VFX_BladeGlow"
	glow.Attachment0, glow.Attachment1 = base, tip
	glow.FaceCamera = true
	glow.Segments = 1
	glow.Texture = TEXTURES.glow
	glow.TextureMode = Enum.TextureMode.Stretch
	glow.TextureSpeed = 0
	glow.Color = ColorSequence.new(LAVENDER)
	glow.LightEmission = 1
	glow.LightInfluence = 0
	glow.Enabled = false
	glow.Parent = part
	local sword: Sword = {
		Bone = bone,
		Length = length,
		Glow = glow,
		GlowFrom = 0,
		GlowTo = 0,
		GlowPower = 0,
		Step = -1,
	}
	swords[bone] = sword
	return sword
end

-- Bıçağın üstündeki nokta (share: 0 kabza, 1 uç).
local function bladePoint(boss: BossHandle, share: number): Vector3?
	local sword = swordOf(boss)
	if sword == nil then
		return nil
	end
	return sword.Bone.TransformedWorldCFrame * Vector3.new(0, sword.Length * share, 0)
end

-- Parçalar -------------------------------------------------------------------------------------------
-- Kesik düzlemi: animasyonda ucun geçtiği yoldan ölçüldü (boss uzayı, model birimi). Kılıç normalin etrafında saat
-- yönünün tersine döner; normal aşağı bakıyorsa kesik soldan sağa gider.
local function slash(normal: Vector3, center: Vector3): Slash
	local n = normal.Unit
	local front = (FORWARD - n * n:Dot(FORWARD)).Unit
	return { Plane = CFrame.fromMatrix(center * SCALE, front, n) }
end

local SLASHES: { [string]: { Slash } } = {
	crescent_slash = { slash(Vector3.new(-0.14, 0.99, -0.02), Vector3.new(0.6, 4.6, -0.7)) },
	moon_dance = {
		slash(Vector3.new(-0.29, 0.91, -0.29), Vector3.new(0.4, 6.8, -1.6)),
		slash(Vector3.new(0.28, -0.95, 0.15), Vector3.new(0.8, 6.0, -1.1)),
		slash(Vector3.new(-0.97, 0.24, -0.02), Vector3.new(1.4, 3.2, -1)),
		slash(Vector3.new(0, 1, -0.02), Vector3.new(0, 3.6, 0)),
	},
	great_slash = { slash(Vector3.new(-0.27, 0.93, -0.24), Vector3.new(0, 6, -1.6)) },
	half_moon_sweep = { slash(Vector3.new(0, -1, 0.04), Vector3.new(0, 2.5, 0)) },
	slash_barrage = {
		slash(Vector3.new(-0.24, 0.95, -0.18), Vector3.new(0.6, 5.8, -1.2)),
		slash(Vector3.new(0.12, -0.99, 0.1), Vector3.new(0.9, 5.2, -0.8)),
		slash(Vector3.new(-0.08, 1, -0.04), Vector3.new(0.8, 4.6, -1.2)),
		slash(Vector3.new(0.13, -0.98, 0.13), Vector3.new(0.9, 5.8, -1.1)),
		slash(Vector3.new(-0.3, 0.95, -0.09), Vector3.new(0.6, 5.2, -1.5)),
		slash(Vector3.new(-0.05, -1, 0.03), Vector3.new(1, 4.8, -1)),
		slash(Vector3.new(0.23, 0.97, 0.02), Vector3.new(1, 5, -1.4)),
		slash(Vector3.new(-0.38, -0.92, -0.04), Vector3.new(1.2, 5.4, -1.1)),
	},
	moonfall = { slash(Vector3.new(-0.95, 0.3, 0), Vector3.new(1.6, 2.6, -0.8)) },
	lunar_execution = { slash(Vector3.new(-0.95, 0.3, 0.05), Vector3.new(1.8, 2.8, -0.6)) },
	moon_pursuit = {
		slash(Vector3.new(-0.14, 0.99, -0.07), Vector3.new(0.7, 4.8, -1.4)),
		slash(Vector3.new(-0.01, -1, 0.09), Vector3.new(1.2, 5.4, -1.6)),
	},
	crescent_barrage = {
		slash(Vector3.new(0.06, 1, 0), Vector3.new(0, 5, 0)),
		slash(Vector3.new(-0.07, -1, 0.03), Vector3.new(0, 7, 0)),
	},
	moon_wheel = {
		slash(Vector3.new(0.12, 1, 0.08), Vector3.new(0, 2.7, 0)),
		slash(Vector3.new(-0.2, 1, -0.1), Vector3.new(0, 3.3, 0)),
	},
}

-- Yatık kesiğin alçak kenarı yere girip düz bir çizgiyle kesilmesin: eğim, kenar yerin üstünde kalacak kadar
-- azaltılır. Dik kesikler yere zaten saplanır, onlara dokunulmaz.
local function clearGround(plane: CFrame, radius: number): CFrame
	local normal = plane.YVector
	local lean = math.sqrt(math.max(1 - normal.Y ^ 2, 0))
	local limit = math.clamp((plane.Y - ARC_CLEARANCE) / radius, 0, 1)
	if lean <= limit or math.abs(normal.Y) < 0.6 then
		return plane
	end
	local side = Vector3.new(normal.X, 0, normal.Z).Unit
	local n = side * limit + UP * (math.sign(normal.Y) * math.sqrt(1 - limit ^ 2))
	return CFrame.fromMatrix(plane.Position, (plane.XVector - n * n:Dot(plane.XVector)).Unit, n)
end

-- Hilal: başı `from` derecesinden `to` derecesine hızla döner. Düzlem boss uzayındadır ve bossla birlikte gider;
-- cast nil ise dünya uzayında sabittir.
local function arc(cast: Cast?, plane: CFrame, radius: number, life: number, from: number, to: number, peak: number)
	if cast then
		plane = clearGround(plane, radius * ARC_GROW)
	end
	flat("arc", life, function(k)
		local base = if cast then frameOf(cast) else CFrame.identity
		if base == nil then
			return nil, 0, 0, 0
		end
		local turn = math.rad(lerp(from, to, easeOut(k, SWEEP_POWER)))
		local size = radius / ARC_EDGE * 2 * lerp(0.95, ARC_GROW, k)
		return base * plane * CFrame.Angles(0, turn, 0), size, size, peak * envelope(k, 0.08, 0.35)
	end)
end

-- Uçan küçük neon hilal: `cf`'nin baktığı yöne `distance` gider, dönerek incelir.
local function flyingCrescent(cf: CFrame, distance: number, width: number, life: number, spin: number)
	local size = crescentSize * (width / crescentSize.X)
	solid("Crescent", life, function(k)
		local moved = cf * CFrame.new(0, 0, -distance * easeOut(k, 2.4)) * CFrame.Angles(0, 0, spin * k)
		local shrink = 1 - k ^ 3
		return moved,
			Vector3.new(size.X * shrink, size.Y * shrink, size.Z * shrink),
			0.05 + 0.6 * k * k,
			WHITE:Lerp(VIOLET, math.min(k * 1.5, 1))
	end)
end

-- Kesik: kılıcın yolunda parlak hilal, arkasında daha küçük ve soluk ikincisi; hilalin başı geçtikçe dış kenardan
-- parçalar savrulur. power: 1 tam kesik, altı hafif (seri vuruş).
local function swing(cast: Cast, cut: Slash, radius: number, power: number)
	local plane = cut.Plane
	local life = 0.2 + 0.16 * power
	arc(cast, plane, radius, life, SWEEP_FROM, SWEEP_TO, 1)
	arc(
		cast,
		plane * CFrame.Angles(math.rad(6), 0, math.rad(5)),
		radius * 0.8,
		life + 0.06,
		SWEEP_FROM - 25,
		SWEEP_TO - 16,
		0.35 + 0.2 * power
	)
	local strong = power >= 0.8
	if strong and cast.Phase >= 2 then
		arc(cast, plane * CFrame.Angles(math.rad(-7), 0, math.rad(-6)), radius * 1.16, 0.3, -70, 118, 0.55)
	end
	for i, degrees in { -40, 18, 74 } do
		local share = (degrees - SWEEP_FROM) / (SWEEP_TO - SWEEP_FROM)
		after(cast, life * (1 - (1 - share) ^ (1 / SWEEP_POWER)), function()
			local base = frameOf(cast)
			if base == nil then
				return
			end
			-- Kesiğin gittiği yöne ve dışa doğru.
			local rim = base * plane * CFrame.Angles(0, math.rad(degrees + randomIn(-8, 8)), 0)
			local from = rim * Vector3.new(radius * 0.94, 0, 0)
			local out, along = rim.XVector, -rim.ZVector
			emit("shard", CFrame.lookAlong(from, out + along * 0.8), math.round(5 * power + 1), 34)
			if strong or i == 2 then
				for _ = 1, if strong then cast.Phase else 1 do
					flyingCrescent(
						CFrame.lookAlong(from, out * 0.8 + along * randomIn(0.2, 0.9), rim.YVector),
						randomIn(7, 12),
						randomIn(3, 4.6),
						randomIn(0.34, 0.5),
						randomIn(-1.2, 1.2)
					)
				end
			end
		end)
	end
end

-- Yerdeki soluk hilal: vurulan alanı gösterir. side 1: sağdan sola, -1: soldan sağa.
local function groundArc(cast: Cast, radius: number, side: number, life: number, peak: number)
	local plane = CFrame.fromMatrix(Vector3.new(0, 0.6, 0), FORWARD, UP * side)
	arc(cast, plane, radius, life, -90, 112, peak)
end

local function groundRing(center: Vector3, from: number, to: number, life: number, peak: number)
	local cf = CFrame.new(groundAt(center) + UP * GROUND_LIFT) * CFrame.Angles(0, randomIn(0, math.pi * 2), 0)
	flat("ring", life, function(k)
		local size = 2 * lerp(from, to, easeOut(k, 3))
		return cf, size, size, peak * envelope(k, 0, 0.25)
	end)
end

-- Düzlemi `dir`'e dik duran halka (atılma kalkışı).
local function gateRing(center: Vector3, dir: Vector3, from: number, to: number, life: number, peak: number)
	local side = dir:Cross(UP).Unit
	local cf = CFrame.fromMatrix(center, side, dir)
	flat("ring", life, function(k)
		local size = 2 * lerp(from, to, easeOut(k, 3))
		return cf, size, size, peak * envelope(k, 0, 0.2)
	end)
end

-- Yerdeki kesik: `center`'da, `dir` boyunca. Önce ince bir çizgi açılır, sonra yavaşça söner.
local function groundScar(center: Vector3, dir: Vector3, length: number, width: number, life: number)
	local ground = groundAt(center)
	local flip = if math.random() < 0.5 then -1 else 1
	local cf = CFrame.fromMatrix(ground + UP * (GROUND_LIFT + randomIn(0, 0.06)), dir * flip, UP)
	flat("scar", life, function(k, age)
		local open = easeOut(age / 0.12, 3)
		return cf, length * lerp(0.5, 1, open), width * open, envelope(k, 0, 0.45)
	end)
end

local function groundCrack(center: Vector3, radius: number, life: number)
	local cf = CFrame.new(groundAt(center) + UP * GROUND_LIFT) * CFrame.Angles(0, randomIn(0, math.pi * 2), 0)
	flat("crack", life, function(k, age)
		local size = 2 * radius * lerp(0.35, 1, easeOut(age / 0.14, 3))
		return cf, size, size, envelope(k, 0, 0.5)
	end)
end

local function ringOfDust(center: Vector3, radius: number, count: number, speed: number)
	local points = EMITTER_POOL.dust
	for i = 1, points do
		local out = CFrame.Angles(0, i / points * math.pi * 2, 0).LookVector
		emit("dust", CFrame.lookAlong(center + out * radius + UP * 0.8, out + UP * 0.25), count, speed)
	end
end

-- Yerden fırlayan hilal bıçak: kavisi yukarı bakar, çıkar ve geri batar.
local function risingCrescent(foot: Vector3, out: Vector3, width: number, life: number)
	local size = crescentSize * (width / crescentSize.X)
	local lean = (UP + out * randomIn(0.15, 0.45)).Unit
	local cf = CFrame.lookAlong(foot, lean, out)
	solid("Crescent", life, function(k, age)
		local rise = easeOut(age / 0.13, 3) - math.max(k - 0.55, 0) / 0.45
		return cf * CFrame.new(0, 0, -size.Z * (rise * 1.25 - 0.6)),
			size,
			math.max(k - 0.6, 0) / 0.4,
			WHITE:Lerp(VIOLET, math.min(k * 1.6, 1))
	end)
end

local function flyingRocks(center: Vector3, count: number, radius: number, power: number)
	for _ = 1, count do
		local turn = CFrame.Angles(0, randomIn(0, math.pi * 2), 0)
		local start = center + turn.LookVector * randomIn(radius * 0.2, radius * 0.8)
		local velocity = turn.LookVector * randomIn(8, 20) * power + UP * randomIn(24, 44) * power
		local spin = Vector3.new(randomIn(-9, 9), randomIn(-9, 9), randomIn(-9, 9))
		local size = Vector3.new(randomIn(0.7, 1.7), randomIn(0.5, 1.1), randomIn(0.7, 1.5))
		solid("Rock", randomIn(0.7, 1), function(k, age)
			local p = start + velocity * age - UP * (60 * age * age)
			return CFrame.new(p) * CFrame.Angles(spin.X * age, spin.Y * age, spin.Z * age),
				size * (1 - math.max(k - 0.75, 0) / 0.25 * 0.9),
				0,
				STONE
		end)
	end
end

-- Kurulma: kılıç giderek parlar, çevreden ışık toplanır, vuruştan hemen önce uçta yıldız belirir.
local function charge(cast: Cast, from: number, to: number, power: number)
	at(cast, from, function()
		local sword = swordOf(cast.Boss)
		if sword then
			sword.GlowFrom, sword.GlowTo, sword.GlowPower = now, cast.Start + to, power
		end
		moteAnchor.Size = Vector3.one * (12 + 8 * power)
		motes.Rate = 50 + 50 * power
	end)
	follow(cast, from, to - 0.05, function()
		local point = bladePoint(cast.Boss, 0.6)
		motes.Enabled = point ~= nil
		if point then
			moteAnchor.CFrame = CFrame.new(point)
		end
	end, function()
		motes.Enabled = false
	end)
	at(cast, to - 0.17, function()
		local tip = bladePoint(cast.Boss, 0.97)
		if tip then
			emit("flare", CFrame.new(tip), 1)
		end
	end)
end

-- Bossun arkasında yükselen ay mührü: kurulma boyunca belirir, `to` anında büyüyüp dağılır.
local function moonBehind(cast: Cast, from: number, to: number, size: number, height: number)
	at(cast, from, function()
		local hold = cast.Start + to - now
		flat("sigil", hold + 0.28, function(_, age)
			local base = frameOf(cast)
			if base == nil then
				return nil, 0, 0, 0
			end
			local burst = math.clamp((age - hold) / 0.28, 0, 1)
			local open = easeOut(age / 0.4, 3)
			local d = size * lerp(0.7, 1, open) * lerp(1, 1.45, easeOut(burst, 2))
			-- Dik durur: görselin üstü yukarı, sağı bossun sağı; yavaşça döner.
			local cf = base
				* CFrame.new(0, height, 6)
				* CFrame.fromMatrix(Vector3.zero, Vector3.xAxis, Vector3.zAxis)
				* CFrame.Angles(0, age * 0.35, 0)
			return cf, d, d, 0.8 * open * (1 - burst)
		end)
	end)
end

-- Yerdeki ay mührü (döner, giderek belirir).
local function groundSigil(center: Vector3, radius: number, life: number, peak: number)
	local turn = randomIn(0, math.pi * 2)
	local ground = groundAt(center) + UP * GROUND_LIFT
	flat("sigil", life, function(k, age)
		local size = 2 * radius * lerp(1.25, 1, easeOut(k, 3))
		return CFrame.new(ground) * CFrame.Angles(0, turn + age * 0.9, 0), size, size, peak * envelope(k, 0.35, 0.92)
	end)
end

-- Vuruşun patlaması: parlama, ışık ve ileri saçılan parçalar.
local function burst(position: Vector3, dir: Vector3, power: number)
	emit("flash", CFrame.new(position), 1)
	lamp(position, 14 + 10 * power, 2 + 2 * power, 0.25 + 0.15 * power)
	emit("shard", CFrame.lookAlong(position, dir), math.round(6 + 8 * power), 40 + 22 * power)
	emit("spark", CFrame.lookAlong(position, dir + UP * 0.3), math.round(8 + 10 * power), 46)
end

-- Yere iniş: yarıklar, iki şok halkası, toz, taş ve yerden çıkan hilal bıçaklar.
local function groundImpact(center: Vector3, radius: number, power: number)
	local ground = groundAt(center)
	groundCrack(ground, radius * 1.2, 1.9)
	groundRing(ground, radius * 0.2, radius * 1.05, 0.5, 1)
	groundRing(ground, radius * 0.1, radius * 1.5, 0.7, 0.5)
	burst(ground + UP * 2.5, UP, power)
	ringOfDust(ground, radius * 0.35, math.round(3 + 2 * power), 20 + radius)
	flyingRocks(ground, math.round(6 + 6 * power), radius * 0.5, power)
	local count = math.round(6 + 4 * power)
	for i = 1, count do
		local out = CFrame.Angles(0, (i + randomIn(-0.2, 0.2)) / count * math.pi * 2, 0).LookVector
		local far = radius * (if i % 2 == 0 then 0.82 else 0.52)
		risingCrescent(ground + out * far, out, randomIn(5, 7.5), randomIn(0.55, 0.8))
	end
end

-- Uçan hilalin altındaki yer: ilerledikçe açılan kesikler ve iki yana savrulan toz.
local function projectilePath(
	cast: Cast,
	hit: number,
	attack: Types.BossAttack,
	step: number,
	scarWidth: number,
	dust: number
)
	local speed = math.max(attack.ProjectileSpeed or 50, 1)
	local range = attack.ProjectileRange or attack.Range
	local half = (attack.Width or 20) / 2
	local base: CFrame? = nil
	at(cast, hit, function()
		base = frameOf(cast)
	end)
	local distance = step * 0.6
	while distance < range do
		local d = distance
		at(cast, hit + d / speed, function()
			local from = base
			if from == nil then
				return
			end
			local dir, side = from.LookVector, from.RightVector
			local center = from.Position + dir * d
			if scarWidth > 0 then
				groundScar(center, dir, step * 1.25, scarWidth, 1.7)
			end
			for _, s in { -1, 1 } do
				local edge = center + side * (s * half * 0.5) + UP * 0.8
				emit("dust", CFrame.lookAlong(edge, side * s + UP * 0.35 + dir * 0.4), dust, 18)
			end
			emit("shard", CFrame.lookAlong(center + UP * 2, dir + UP * 0.5), 3, 22)
		end)
		distance += step
	end
end

-- Atılma: kalkışta dik halka ve toz; yol boyunca bossun önünde açılan ışık yayı ve arkasında uzayan şeritler;
-- geçtiği yerde art arda açılan dikey kesikler ve ince bir yer yarığı.
local function dash(cast: Cast, from: number, to: number, range: number, width: number)
	local hold = to - from
	local start: CFrame? = nil
	at(cast, from, function()
		local base = frameOf(cast)
		if base == nil then
			return
		end
		start = base
		local dir = base.LookVector
		gateRing(base.Position + UP * 6 + dir * 3, dir, 2, 12, 0.38, 1)
		burst(base.Position + UP * 6 + dir * 5, dir, 0.4)
		for _, s in { -1, 1 } do
			local side = base.RightVector * s
			emit("dust", CFrame.lookAlong(base.Position + side * 2 + UP, side * 0.7 - dir + UP * 0.3), 5, 26)
			-- Işık yayı: önü kılıcın ucunda, çapraz iki düzlem; atılma bitince dağılır.
			flat("wake", hold + 0.18, function(_, age)
				local pose = frameOf(cast)
				if pose == nil then
					return nil, 0, 0, 0
				end
				local open = easeOut(age / 0.16, 2)
				local spent = math.clamp((age - hold) / 0.18, 0, 1)
				local span = lerp(5, 13 + width * 0.5, open) * (1 + 0.35 * spent)
				local length = span * lerp(1.1, 2, open)
				local cf = pose * CFrame.new(0, 5.6, -DASH_FRONT + length / 2) * CFrame.Angles(0, 0, math.rad(s * 24))
				return cf, span, length, 0.9 * open * (1 - spent)
			end)
		end
		-- İki şerit: başlangıçtan bossa kadar uzar, sonra incelip söner.
		for i, height in { 3.4, 8 } do
			local offset = if i == 1 then -width * 0.3 else width * 0.3
			local tail = base.Position + base.RightVector * offset + UP * height
			local head = tail
			flat("streak", hold + 0.34, function(_, age)
				local pose = if age <= hold + 0.05 then frameOf(cast) else nil
				if pose then
					head = pose.Position + pose.RightVector * offset + UP * height
				end
				local path = head - tail
				local length = math.max(path.Magnitude, 0.5)
				local along = if path.Magnitude > 0.5 then path.Unit else dir
				local fade = 1 - math.clamp((age - hold) / 0.34, 0, 1)
				-- Yan yatık: hem üstten hem yandan görünür.
				local normal = (UP + along:Cross(UP) * (if i == 1 then 0.8 else -0.8)).Unit
				return CFrame.fromMatrix(tail + path / 2, along, normal),
					length * 1.08,
					lerp(0.8, 4.4, fade),
					0.95 * fade
			end)
		end
	end)
	local count = math.clamp(math.floor(range / 9), 2, 6)
	for i = 1, count do
		local share = (i - 0.5) / count
		at(cast, lerp(from, to, share) + 0.09, function()
			local base = start
			local pose = frameOf(cast)
			if base == nil or pose == nil then
				return
			end
			local dir = base.LookVector
			local side = base.RightVector * (if i % 2 == 0 then 1 else -1)
			local p = base.Position + dir * math.min(range * share, (pose.Position - base.Position).Magnitude)
			-- Yana yatık dikey kesik: arkadan öne iner, sırayla sağa ve sola yatar.
			local normal = (side + UP * 0.55).Unit
			local front = (dir - normal * normal:Dot(dir)).Unit
			arc(nil, CFrame.fromMatrix(p + UP * 5.5, front, normal), 9 + (i % 3), 0.36, -190, 20, 0.95)
			flyingCrescent(
				CFrame.lookAlong(p + UP * randomIn(5, 8), side + UP * randomIn(-0.2, 0.6), dir),
				width * 1.2,
				randomIn(4, 6),
				0.4,
				randomIn(-0.8, 0.8)
			)
			emit("shard", CFrame.lookAlong(p + UP * 5, side + UP * 0.4), 4, 28)
			groundScar(p, dir, range / count * 1.2, 3, 1)
		end)
	end
end

-- Atılmanın sonu: ayakların sürüklediği toz ve kısa halka.
local function skid(cast: Cast)
	local base = frameOf(cast)
	if base == nil then
		return
	end
	local dir = base.LookVector
	groundRing(base.Position, 2, 10, 0.4, 0.6)
	for _, s in { -1, 1 } do
		local side = base.RightVector * s
		emit(
			"dust",
			CFrame.lookAlong(base.Position + side * 2 + dir * 2 + UP * 0.8, dir + side * 0.6 + UP * 0.2),
			4,
			24
		)
	end
end

-- Uyarılar (TelegraphRenderer) ---------------------------------------------------------------------------
local function onTelegraph(shape: number, origin: Vector3, length: number, _: number, dir: Vector3, width: number)
	for i = #warnings, 1, -1 do
		if now - warnings[i].Time > TELEGRAPH_MEMORY then
			table.remove(warnings, i)
		end
	end
	table.insert(warnings, { Time = now, Shape = shape, Origin = origin, Length = length, Dir = dir, Width = width })
end

-- Bu saldırıya ait uyarılar: aynı şekil ve boy, saldırı başlarken çizilmiş.
local function warningsOf(cast: Cast, shape: number, length: number): { Warning }
	local found = {}
	for _, w in warnings do
		if w.Shape == shape and math.abs(w.Length - length) < 0.05 and math.abs(w.Time - cast.Start) < 0.5 then
			table.insert(found, w)
		end
	end
	return found
end

-- Saldırılar --------------------------------------------------------------------------------------------
local function reachOf(cast: Cast): number
	return BLADE_REACH[math.min(cast.Phase, 2)]
end

local ATTACKS: { [string]: (cast: Cast, attack: Types.BossAttack) -> () } = {}

-- Belden tek geniş kesik; hilal mermisi kesiğin içinden çıkar.
function ATTACKS.crescent_slash(cast: Cast, attack: Types.BossAttack)
	local hit = hitTimes(attack)[1]
	charge(cast, hit * 0.35, hit, 0.6)
	at(cast, hit - LEAD, function()
		swing(cast, SLASHES.crescent_slash[1], reachOf(cast) + 1, 1)
	end)
	at(cast, hit, function()
		local base = frameOf(cast)
		if base then
			burst(base * Vector3.new(0, 4.5, -8), base.LookVector, 0.5)
			groundRing(base.Position, 3, 13, 0.4, 0.6)
		end
	end)
	projectilePath(cast, hit, attack, 15, 0, 3)
end

-- Üç hızlı darbe (çapraz, ters çapraz, dikey), sonra tam tur geniş kesik.
function ATTACKS.moon_dance(cast: Cast, attack: Types.BossAttack)
	local hits = hitTimes(attack)
	local finalRange = attack.FinalRange or attack.Range
	charge(cast, hits[1] * 0.35, hits[1], 0.4)
	for i, hit in hits do
		if i < #hits then
			at(cast, hit - LEAD, function()
				local cuts = SLASHES.moon_dance
				swing(cast, cuts[(i - 1) % 3 + 1], reachOf(cast), 0.7)
				local base = frameOf(cast)
				if base then
					lamp(base * Vector3.new(0, 5, -8), 16, 2, 0.2)
				end
			end)
		else
			at(cast, hit - 0.1, function()
				-- Tam tur: birbirinin karşısında iki hilal döner.
				local plane = SLASHES.moon_dance[4].Plane
				arc(cast, plane, finalRange, 0.5, -230, 120, 1)
				arc(cast, plane, finalRange, 0.5, -50, 300, 0.7)
				groundArc(cast, finalRange, 1, 0.55, 0.5)
			end)
			at(cast, hit, function()
				local base = frameOf(cast)
				if base == nil then
					return
				end
				swing(cast, SLASHES.moon_dance[4], finalRange * 0.86, 1)
				burst(base * Vector3.new(0, 4.5, -9), base.LookVector, 0.6)
				groundRing(base.Position, 5, finalRange, 0.45, 0.8)
				ringOfDust(base.Position, 6, 2, 30)
			end)
		end
	end
end

-- Dev kesik: bossun arkasında ay yükselir, kılıç uzun süre dolar; hilal yeri yararak ilerler.
function ATTACKS.great_slash(cast: Cast, attack: Types.BossAttack)
	local hit = hitTimes(attack)[1]
	charge(cast, hit * 0.25, hit, 1)
	moonBehind(cast, hit * 0.2, hit, 30, 11)
	at(cast, hit - LEAD, function()
		local cut = SLASHES.great_slash[1]
		swing(cast, cut, reachOf(cast) * 1.2, 1)
		arc(cast, cut.Plane * CFrame.Angles(0, 0, math.rad(9)), reachOf(cast) * 1.42, 0.42, -70, 104, 0.6)
	end)
	at(cast, hit, function()
		local base = frameOf(cast)
		if base == nil then
			return
		end
		burst(base * Vector3.new(0, 6, -10), base.LookVector, 1)
		groundRing(base.Position, 4, 24, 0.55, 0.9)
		ringOfDust(base.Position, 6, 3, 34)
		flyingRocks(base * Vector3.new(0, 0, -8), 8, 7, 0.8)
	end)
	projectilePath(cast, hit, attack, 14, 7, 4)
end

-- Sağa sola hızlı kesik yağmuru.
function ATTACKS.slash_barrage(cast: Cast, attack: Types.BossAttack)
	local hits = hitTimes(attack)
	charge(cast, hits[1] * 0.35, hits[1], 0.6)
	local cuts = SLASHES.slash_barrage
	for i, hit in hits do
		at(cast, hit - LEAD, function()
			swing(cast, cuts[(i - 1) % #cuts + 1], reachOf(cast) * randomIn(0.92, 1.06), 0.45)
		end)
		at(cast, hit, function()
			local base = frameOf(cast)
			if base then
				local side = if i % 2 == 0 then 1 else -1
				lamp(base * Vector3.new(0, 5, -9), 16, 2.2, 0.18)
				emit("spark", CFrame.lookAlong(base * Vector3.new(side * 4, 5, -10), base.LookVector), 5, 44)
				if i % 2 == 1 then
					groundRing(base.Position, 3, 12, 0.32, 0.45)
				end
			end
		end)
	end
end

-- Alçaktan soldan sağa yarım daire: hilal yere yakın, kenarında kesikle birlikte sırayla bıçaklar çıkar.
function ATTACKS.half_moon_sweep(cast: Cast, attack: Types.BossAttack)
	local hit = hitTimes(attack)[1]
	local radius = attack.Range
	local half = (attack.Angle or 180) / 2
	charge(cast, hit * 0.35, hit, 0.8)
	at(cast, hit - LEAD, function()
		swing(cast, SLASHES.half_moon_sweep[1], radius, 1)
		groundArc(cast, radius, -1, 0.6, 0.65)
	end)
	at(cast, hit, function()
		local base = frameOf(cast)
		if base then
			burst(base * Vector3.new(0, 3.5, -9), base.LookVector, 0.6)
			groundRing(base.Position, 4, radius, 0.45, 0.55)
		end
	end)
	local count = 9
	for i = 1, count do
		at(cast, hit - 0.02 + 0.016 * i, function()
			local base = frameOf(cast)
			if base == nil then
				return
			end
			local angle = math.rad(lerp(half - 6, 6 - half, (i - 1) / (count - 1))) -- soldan sağa
			local out = (base * CFrame.Angles(0, angle, 0)).LookVector
			risingCrescent(base.Position + out * radius * 0.86, out, randomIn(5, 6.6), randomIn(0.45, 0.6))
			if i % 2 == 1 then
				emit("dust", CFrame.lookAlong(base.Position + out * radius * 0.7 + UP, out + UP * 0.3), 3, 20)
			end
		end)
	end
end

-- Ok gibi atılma.
function ATTACKS.piercing_moon(cast: Cast, attack: Types.BossAttack)
	local from = ticks(attack.Telegraph) + MOVE_LAG
	local to = from + dashTime(attack)
	charge(cast, from * 0.35, from, 0.8)
	dash(cast, from, to, attack.Range, attack.Width or 5)
	at(cast, to, function()
		skid(cast)
	end)
	-- Kayarken kılıç yana savrulur.
	at(cast, to + 0.1, function()
		swing(cast, SLASHES.moon_pursuit[2], reachOf(cast) * 0.95, 0.45)
	end)
end

-- Art arda atılma: her birinin başında bir kesik (sağdan sola, soldan sağa, saplama).
function ATTACKS.moon_pursuit(cast: Cast, attack: Types.BossAttack)
	local run = dashTime(attack)
	local pause = ticks(attack.HitInterval or 0.5)
	local first = ticks(attack.Telegraph)
	for i = 1, attack.Hits or 1 do
		local from = first + MOVE_LAG + (i - 1) * (run + pause)
		local to = from + run
		charge(cast, from - (if i == 1 then first * 0.6 else pause * 0.8), from, 0.7)
		dash(cast, from, to, attack.Range, attack.Width or 6)
		local cut = SLASHES.moon_pursuit[(i - 1) % 3 + 1]
		if cut then
			at(cast, from, function()
				swing(cast, cut, reachOf(cast), 0.8)
			end)
		end
		at(cast, to, function()
			skid(cast)
		end)
	end
end

-- Ay düşüşü: iniş yerinde ay mührü döner; sıçrayışta toz, havada dikey hilal, inişte yer yarılır.
function ATTACKS.moonfall(cast: Cast, attack: Types.BossAttack)
	local hit = hitTimes(attack)[1]
	local radius = attack.Width or 15
	local takeOff = hit - (attack.LeapTime or 0.6)
	charge(cast, takeOff * 0.3, takeOff, 0.7)
	at(cast, 0.15, function()
		for _, w in warningsOf(cast, ProjectileProtocol.SHAPE_CIRCLE, radius) do
			groundSigil(w.Origin, radius, hit - 0.15, 0.7)
		end
	end)
	at(cast, takeOff, function()
		local base = frameOf(cast)
		if base then
			groundCrack(base.Position, 8, 1.2)
			groundRing(base.Position, 2, 14, 0.45, 0.8)
			ringOfDust(base.Position, 2, 3, 26)
		end
	end)
	at(cast, takeOff + 0.3, function()
		-- Havadaki takla: hilal bossun çevresinde öne doğru döner.
		arc(cast, SLASHES.moonfall[1].Plane, reachOf(cast) * 0.9, 0.34, -330, 10, 0.8)
	end)
	at(cast, hit - LEAD, function()
		swing(cast, SLASHES.moonfall[1], reachOf(cast), 1)
	end)
	at(cast, hit, function()
		local base = frameOf(cast)
		if base then
			groundImpact(base.Position, radius, 1)
		end
	end)
end

-- Her yöne hilal: kurulurken hilaller bossun çevresinde dönerek toplanır, her dalgada dışa fırlar.
function ATTACKS.crescent_barrage(cast: Cast, attack: Types.BossAttack)
	local count = math.min(attack.Count or 16, 16)
	local hits = hitTimes(attack)
	charge(cast, hits[1] * 0.3, hits[1], 0.9)
	at(cast, 0.15, function()
		local base = frameOf(cast)
		if base then
			groundSigil(base.Position, 17, hits[#hits] - 0.05, 0.75)
		end
	end)
	for wave, hit in hits do
		local from = if wave == 1 then hit * 0.35 else hits[wave - 1] + 0.16
		at(cast, from, function()
			local hold = cast.Start + hit - now
			local turnBase = if wave % 2 == 0 then math.pi / count else 0
			for i = 1, count do
				local angle = (i - 1) / count * math.pi * 2 + turnBase
				local high = i % 2 == 0
				solid("Crescent", hold, function(k)
					local base = frameOf(cast)
					if base == nil then
						return nil, Vector3.one, 1, WHITE
					end
					-- İki sıra (alçak, yüksek) açılır, hızlanarak döner ve içe toplanır; vuruşta mermiler buradan çıkar.
					local open = easeOut(k * 3, 3)
					local out = CFrame.Angles(0, angle - (1 - k) ^ 2 * 4.5, 0)
					local r = lerp(13, 8.5, k * k) * lerp(0.4, 1, open)
					local p = base.Position + out.LookVector * r + UP * lerp(1, if high then 6.4 else 2.6, open)
					local cf = CFrame.lookAlong(
						p,
						out.LookVector + out.RightVector * 0.9,
						UP + out.LookVector * (if high then 0.7 else -0.4)
					)
					return cf, crescentSize * (0.4 * open + 0.04), 0.7 - 0.7 * open, WHITE:Lerp(LAVENDER, 1 - k)
				end)
			end
		end)
		at(cast, hit - 0.06, function()
			local cut = SLASHES.crescent_barrage[(wave - 1) % 2 + 1]
			local r = reachOf(cast)
			arc(cast, cut.Plane, r, 0.42, -240, 130, 1)
			arc(cast, cut.Plane, r, 0.42, -60, 310, 0.75)
		end)
		at(cast, hit, function()
			local base = frameOf(cast)
			if base == nil then
				return
			end
			burst(base * Vector3.new(0, 5, 0), UP, 0.8)
			groundRing(base.Position, 4, 24, 0.5, 1)
			groundRing(base.Position, 2, 32, 0.7, 0.45)
			ringOfDust(base.Position, 5, 3, 34)
			if wave == #hits then
				groundCrack(base.Position, 13, 1.5)
			end
		end)
	end
end

-- Dönen kılıç: vurulan alanın kenarında hilaller bossla birlikte testere gibi döner, her vuruşta halka ve hilal atar.
local WHEEL_BLADES = 6
function ATTACKS.moon_wheel(cast: Cast, attack: Types.BossAttack)
	local hits = hitTimes(attack)
	local first, last = hits[1], hits[#hits]
	local radius = attack.Range + 1.5 -- vuruşun ulaştığı yer (oyuncunun yarıçapıyla)
	local spin = math.pi * 2 / math.max(ticks(attack.HitInterval or 0.5), TICK) -- radyan/sn: her vuruşta bir tur
	charge(cast, first * 0.35, first, 0.7)
	-- Bossun bakışından bağımsız, sabit hızda dönen düzlem.
	local function turning(plane: CFrame, offset: number, age: number): CFrame?
		local base = frameOf(cast)
		return if base then CFrame.new(base.Position) * plane * CFrame.Angles(0, offset + age * spin, 0) else nil
	end
	at(cast, first - 0.12, function()
		local life = cast.Start + last + 0.3 - now
		local size = radius / ARC_EDGE * 2
		local function wheel(plane: CFrame, offset: number, peak: number)
			flat("arc", life, function(k, age)
				return turning(plane, offset, age), size, size, peak * envelope(k, 0.05, 0.92)
			end)
		end
		-- Ters yöne yatık iki düzlem ve yere yakın soluk bir tane, her birinde karşılıklı iki hilal.
		local tilted = SLASHES.moon_wheel
		for i = 0, 1 do
			wheel(tilted[1].Plane, i * math.pi, 1)
			wheel(tilted[2].Plane, (i + 0.5) * math.pi, 0.7)
			wheel(CFrame.new(0, 0.7, 0), (i + 0.25) * math.pi, 0.55)
		end
		for i = 0, WHEEL_BLADES - 1 do
			local plane = tilted[i % 2 + 1].Plane
			local offset = i / WHEEL_BLADES * math.pi * 2
			solid("Crescent", life, function(k, age)
				local rim = turning(plane, offset, age)
				if rim == nil then
					return nil, Vector3.one, 1, WHITE
				end
				local open = easeOut(age / 0.25, 3) * (1 - math.max(k - 0.93, 0) / 0.07)
				-- Sırtı dışa ve dönüş yönüne bakar.
				local cf = CFrame.lookAlong(
					rim * Vector3.new(radius * lerp(0.4, 0.92, open), 0, 0),
					rim.XVector - rim.ZVector * 0.7,
					rim.YVector
				)
				return cf, crescentSize * (0.62 * open + 0.02), 0.1, WHITE:Lerp(LAVENDER, 0.35)
			end)
		end
	end)
	for i, hit in hits do
		at(cast, hit, function()
			local base = frameOf(cast)
			if base == nil then
				return
			end
			groundRing(base.Position, radius * 0.45, radius, 0.36, 0.9)
			lamp(base * Vector3.new(0, 4, 0), 18, 2.2, 0.25)
			for s = 1, 3 do
				local out = CFrame.Angles(0, (s / 3 + i * 0.17) * math.pi * 2, 0)
				local dir = out.LookVector + out.RightVector
				local edge = base.Position + out.LookVector * radius * 0.85
				emit("shard", CFrame.lookAlong(edge + UP * 4, dir), 4, 30)
				emit("dust", CFrame.lookAlong(edge + UP * 0.8, dir + UP * 0.2), 2, 20)
				flyingCrescent(CFrame.lookAlong(edge + UP * randomIn(2.5, 5), dir), 6, randomIn(3, 4), 0.34, 0)
			end
		end)
	end
end

-- Dikey infaz: kılıç aya kalkar, her oyuncunun şeridinde bir ışık çizgisi belirir; vuruşta şeride boydan boya dev
-- hilal iner ve yer yarılır.
function ATTACKS.lunar_execution(cast: Cast, attack: Types.BossAttack)
	local hit = hitTimes(attack)[1]
	local length = attack.ProjectileRange or attack.Range
	local width = attack.Width or 14
	charge(cast, hit * 0.2, hit, 1)
	moonBehind(cast, hit * 0.2, hit, 34, 14)
	local lines: { Warning } = {}
	at(cast, 0.2, function()
		lines = warningsOf(cast, ProjectileProtocol.SHAPE_LINE, length)
		for _, line in lines do
			local cf = CFrame.fromMatrix(line.Origin + line.Dir * (length / 2) + UP * GROUND_LIFT, line.Dir, UP)
			flat("streak", hit - 0.2, function(k)
				-- Şeridin ortasındaki çizgi uzar, vuruşa doğru kalınlaşıp parlar.
				return cf, length * easeOut(k * 1.6, 2), lerp(0.8, 3.2, k * k), lerp(0.35, 1, k)
			end)
		end
	end)
	at(cast, hit - LEAD, function()
		swing(cast, SLASHES.lunar_execution[1], reachOf(cast) * 1.05, 1)
	end)
	at(cast, hit - 0.03, function()
		for _, line in lines do
			local center = line.Origin + line.Dir * (length / 2)
			local radius = length / 2
			-- Hilal yakın uçtan yükselip uzak uca iner; iki yana yatık iki kat, her yönden görünür.
			for _, lean in { -16, 16 } do
				local plane = CFrame.fromMatrix(center + UP, line.Dir, UP:Cross(line.Dir))
					* CFrame.Angles(math.rad(lean), 0, 0)
				arc(nil, plane, radius, 0.46, -165, 12, if lean < 0 then 1 else 0.75)
			end
		end
	end)
	at(cast, hit, function()
		for index, line in lines do
			local center = line.Origin + line.Dir * (length / 2)
			local side = line.Dir:Cross(UP).Unit
			groundScar(center, line.Dir, length * 1.05, width * 0.62, 2.2)
			if index <= 2 then
				burst(center + UP * 3, UP, 0.7)
				flyingRocks(center, 5, width * 0.6, 0.9)
			end
			for _, s in { -1, 1 } do
				if index <= 3 then
					local p = center + line.Dir * (length * 0.2 * s) + side * (s * width * 0.2)
					emit("dust", CFrame.lookAlong(p + UP * 0.8, side * s + UP * 0.35), 5, 28)
				end
				for _, share in { -0.3, 0.3 } do
					local p = center + line.Dir * (length * share) + side * (s * width * 0.2)
					risingCrescent(p, side * s, randomIn(5, 7), randomIn(0.5, 0.7))
				end
			end
		end
		local base = frameOf(cast)
		if base then
			groundRing(base.Position, 3, 14, 0.45, 0.7)
		end
	end)
end

-- Faz 2 geçişi: parlama model değişimini örter, boss yerden kesilirken yer yarılır, hilaller çevresinde dönerek
-- yükselip dışa savrulur.
local ORBIT_COUNT = 8
local ORBIT_TIME = 2.4
local ERUPTION = 0.35 -- sn; animasyonda bossun patlayarak yükseldiği an (PhaseTwo)

local function phaseTwo(boss: BossHandle)
	local cast: Cast = { Boss = boss, Phase = 2, Start = now, Alive = true }
	local base = frameOf(cast)
	if base == nil then
		return
	end
	auraBoss = boss
	emit("flash", base * CFrame.new(0, 7, 0), 3)
	lamp(base * Vector3.new(0, 7, 0), 24, 4, 0.5)
	groundSigil(base.Position, 16, 1.4, 0.9)
	at(cast, ERUPTION, function()
		local pose = frameOf(cast)
		if pose == nil then
			return
		end
		groundImpact(pose.Position, 14, 1)
		emit("flash", pose * CFrame.new(0, 8, 0), 2)
		gateRing(pose * Vector3.new(0, 8, 0), pose.LookVector, 3, 18, 0.5, 0.8)
		for i = 1, ORBIT_COUNT do
			local angle = i / ORBIT_COUNT * math.pi * 2
			solid("Crescent", ORBIT_TIME, function(k, age)
				local center = frameOf(cast)
				if center == nil then
					return nil, Vector3.one, 1, WHITE
				end
				local open = easeOut(age / 0.35, 3)
				local away = math.max(k - 0.75, 0) / 0.25 -- son çeyrekte dışa savrulur
				local turn = CFrame.Angles(0, angle + age * lerp(6.5, 3, k), 0)
				local r = lerp(2, 9 + 1.5 * math.sin(age * 3 + i), open) + 26 * away * away
				local p = center.Position + turn.LookVector * r + UP * (4 + 5 * k + math.sin(age * 4 + i * 2) * 1.3)
				-- Teğet yönde uçar, hafif içe yatık.
				local cf = CFrame.lookAlong(p, -turn.RightVector, (UP - turn.LookVector * 0.4).Unit)
				return cf, crescentSize * (0.55 * open * (1 - away * 0.7)), 0.05 + 0.95 * away, WHITE:Lerp(LAVENDER, k)
			end)
		end
	end)
	for i = 1, 5 do
		at(cast, ERUPTION + 0.22 * i, function()
			local pose = frameOf(cast)
			if pose then
				emit("shard", CFrame.lookAlong(pose * Vector3.new(0, 3, 0), UP), 6, 40)
				groundRing(pose.Position, 3, 12 + i, 0.4, 0.4)
			end
		end)
	end
end

-- Kare döngüsü ----------------------------------------------------------------------------------------
local function stepEvents()
	local i = 1
	while i <= #events do
		local event = events[i]
		local cast = event.Cast
		if cast.Alive and now >= event.At and cast.Boss.Pose() == nil then
			cast.Alive = false -- boss öldü ya da çizilmiyor: saldırının kalanı düşer
		end
		if not cast.Alive then
			table.remove(events, i)
		elseif now >= event.At then
			table.remove(events, i)
			event.Run()
		else
			i += 1
		end
	end
	for k = #followers, 1, -1 do
		local f = followers[k]
		if not f.Cast.Alive or now >= f.To then
			table.remove(followers, k)
			if f.Done then
				f.Done()
			end
		elseif now >= f.From then
			f.Run((now - f.From) / math.max(f.To - f.From, 1e-3))
		end
	end
end

local function stepFlats()
	for i = #flats, 1, -1 do
		local item = flats[i]
		local age = now - item.Start
		local cf: CFrame?, width, length, alpha = nil, 0, 0, 0
		if age < item.Life then
			cf, width, length, alpha = item.Update(age / item.Life, age)
		end
		if cf == nil then
			flats[i] = flats[#flats]
			flats[#flats] = nil
			item.Beam.Enabled = false
			item.Part.CFrame = PARK
			table.insert(freeFlats[item.Kind], item)
			continue
		end
		item.Part.CFrame = cf
		if width ~= item.Width then
			item.Width = width
			item.Beam.Width0, item.Beam.Width1 = width, width
		end
		if length ~= item.Length then
			item.Length = length
			item.A0.Position = Vector3.new(0, 0, -length / 2)
			item.A1.Position = Vector3.new(0, 0, length / 2)
		end
		local step = math.clamp(math.round(alpha * FADE_STEPS), 0, FADE_STEPS)
		if step ~= item.Step then
			item.Step = step
			item.Beam.Transparency = fades[step]
			item.Beam.Enabled = step > 0
			if TINTED[item.Kind] then
				item.Beam.Color = tints[step]
			end
		end
	end
end

local function stepSolids()
	for i = #solids, 1, -1 do
		local item = solids[i]
		local age = now - item.Start
		local cf: CFrame?, size, transparency, color = nil, Vector3.one, 1, WHITE
		if age < item.Life then
			cf, size, transparency, color = item.Update(age / item.Life, age)
		end
		local part = item.Part
		if cf == nil then
			solids[i] = solids[#solids]
			solids[#solids] = nil
			part.Transparency = 1
			part.CFrame = PARK
			table.insert(freeSolids[item.Kind], item)
			continue
		end
		part.Size = size
		part.CFrame = if item.Kind == "Crescent" then cf * crescentOffset else cf
		part.Transparency = transparency
		part.Color = color
	end
end

local function stepSwords()
	for _, sword in swords do
		-- Parlama giderek artar ve titrer; süre bitince (vuruş) hızla söner.
		local span = math.max(sword.GlowTo - sword.GlowFrom, 1e-3)
		local k = (now - sword.GlowFrom) / span
		local level = 0
		if k >= 0 and k < 1 then
			level = k * (0.8 + 0.2 * math.sin(now * (18 + 26 * k)))
		elseif k >= 1 then
			level = 1 - (now - sword.GlowTo) / 0.18
		end
		local step = math.clamp(math.round(level * sword.GlowPower * 0.85 * FADE_STEPS), 0, FADE_STEPS)
		if step ~= sword.Step then
			sword.Step = step
			sword.Glow.Enabled = step > 0 and loaded.glow == true
			sword.Glow.Transparency = fades[step]
			local width = lerp(2.5, 6.5, step / FADE_STEPS)
			sword.Glow.Width0, sword.Glow.Width1 = width, width
		end
	end
end

local function stepAura()
	local boss = auraBoss
	if boss == nil then
		return
	end
	local position = boss.Pose()
	if position == nil then
		auraBoss = nil
		aura.Enabled = false
		auraAnchor.CFrame = PARK
		return
	end
	auraAnchor.CFrame = CFrame.new(position + UP * 4)
	aura.Enabled = true
end

local function step(dt: number)
	if paused then
		return
	end
	now += dt
	stepEvents()
	stepFlats()
	stepSolids()
	stepSwords()
	stepAura()
	for _, item in lamps do
		if item.Power > 0 then
			local k = (now - item.Start) / item.Life
			if k >= 1 then
				item.Power = 0
				item.Light.Brightness = 0
				item.Part.CFrame = PARK
			else
				item.Light.Brightness = item.Power * gain * (1 - k) ^ 1.5
			end
		end
	end
end

-- Görseller iner inmez açılır; yüklenemeyen görselin flat'leri çizilmez.
local function preload()
	local names: { [string]: string } = {}
	local ids = {}
	for name, id in TEXTURES do
		names[id] = name
		table.insert(ids, id)
	end
	ContentProvider:PreloadAsync(ids, function(id: string, status: Enum.AssetFetchStatus)
		local name = names[id]
		if name == nil then
			return
		end
		if status == Enum.AssetFetchStatus.Success then
			loaded[name] = true
		else
			warn(`[CrescentMoonVFX] "{name}" görseli yüklenemedi ({status.Name}), efekt onsuz çizilir`)
		end
	end)
end

-- Haritanın pozlaması yüksekse (Config/Skies) parlaklık kısılır: mor renkler beyaza dönmesin.
local function refreshGain()
	local wanted = math.clamp(2 ^ (-0.6 * Lighting.ExposureCompensation), 0.5, 1.2)
	if math.abs(wanted - gain) < 0.02 then
		return
	end
	gain = wanted
	for kind, list in emitters do
		for _, e in list do
			e.Item.Brightness = if kind == "dust" then 1 else 1.6 * gain
		end
	end
	motes.Brightness = 1.6 * gain
	aura.Brightness = 1.6 * gain
end

function CrescentMoonVFX.Init()
	local f = Instance.new("Folder")
	f.Name = "CrescentMoonVFX"
	f.Parent = workspace
	folder = f

	for i = 0, FADE_STEPS do
		fades[i] = NumberSequence.new(1 - i / FADE_STEPS)
		tints[i] = ColorSequence.new(FADE_COLOR:Lerp(Color3.new(1, 1, 1), i / FADE_STEPS))
	end

	local model = ModelTemplate.FromAssets("Projectiles", "Crescent", "CrescentMoonVFX")
	local root = model and model:FindFirstChild("Root")
	if model and root and root:IsA("BasePart") then
		root:ClearAllChildren()
		crescentTemplate = root
		crescentSize = root.Size
		crescentOffset = (model :: Model):GetPivot():ToObjectSpace(root.CFrame)
	end

	for kind, count in FLAT_POOL do
		freeFlats[kind] = {}
		for _ = 1, count do
			table.insert(freeFlats[kind], newFlat(kind))
		end
	end
	for kind, count in SOLID_POOL do
		freeSolids[kind] = {}
		for _ = 1, count do
			table.insert(freeSolids[kind], newSolid(kind))
		end
	end
	for kind, count in EMITTER_POOL do
		emitters[kind] = {}
		emitterCursor[kind] = 0
		for _ = 1, count do
			local part = newAnchor(kind)
			table.insert(emitters[kind], { Part = part, Item = newEmitter(part, EMITTERS[kind]) })
		end
	end
	for _ = 1, LIGHT_POOL do
		local part = newAnchor("Lamp")
		local light = Instance.new("PointLight")
		light.Color = LAVENDER
		light.Brightness = 0
		light.Shadows = false
		light.Parent = part
		table.insert(lamps, { Part = part, Light = light, Start = 0, Life = 1, Power = 0 })
	end

	-- Kurulurken kılıca doğru akan ışık taneleri.
	moteAnchor = newAnchor("Motes")
	motes = newEmitter(moteAnchor, {
		Texture = TEXTURES.glow,
		Color = ColorSequence.new(VIOLET, MOON),
		Size = keys(0, 0.3, 0.6, 1.1, 1, 0.2),
		Transparency = keys(0, 1, 0.3, 0.25, 1, 0),
		Lifetime = NumberRange.new(0.38, 0.52),
		Speed = NumberRange.new(14, 20),
		Shape = Enum.ParticleEmitterShape.Sphere,
		ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		LightEmission = 1,
		Enabled = false,
	})
	-- Faz 2'de bossun çevresinden yükselen seyrek hilaller.
	auraAnchor = newAnchor("Aura")
	auraAnchor.Size = Vector3.new(7, 7, 7)
	aura = newEmitter(auraAnchor, {
		Texture = TEXTURES.shard,
		Color = ColorSequence.new(LAVENDER, VIOLET),
		Size = keys(0, 0, 0.25, 0.9, 1, 0),
		Transparency = keys(0, 0.3, 0.6, 0.4, 1, 1),
		Lifetime = NumberRange.new(0.8, 1.4),
		Speed = NumberRange.new(3, 6),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-120, 120),
		EmissionDirection = Enum.NormalId.Top,
		SpreadAngle = Vector2.new(20, 20),
		LightEmission = 0.8,
		Rate = 9,
		Enabled = false,
	})

	TelegraphRenderer.AddListener(onTelegraph)
	RunService.PreRender:Connect(step)
	task.spawn(preload)
	task.spawn(function()
		local runState = ReplicatedStorage:WaitForChild("RunState")
		paused = runState:GetAttribute("Paused") == true
		runState:GetAttributeChangedSignal("Paused"):Connect(function()
			paused = runState:GetAttribute("Paused") == true
		end)
	end)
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
	refreshGain()
	local running = casts[boss.Uid]
	if phase >= 2 then
		if running then
			running.Phase = phase
		end
		if previousPhase and phase > previousPhase then
			phaseTwo(boss)
		elseif auraBoss == nil then
			auraBoss = boss
		end
	end
	local play = ATTACKS[attackId]
	if attack == nil or play == nil then
		return
	end
	if running then
		running.Alive = false
	end
	local cast: Cast = { Boss = boss, Phase = phase, Start = now, Alive = true }
	casts[boss.Uid] = cast
	play(cast, attack)
end

return CrescentMoonVFX
