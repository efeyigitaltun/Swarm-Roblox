-- Studio komut satırı betiği: içe aktarılan .glb modellerini oyunun beklediği hâle getirir.
-- 1) Projectiles ve Effects klasörlerindeki .glb'leri Studio'da 3D Importer ile içe aktarın (ayarlar ve renk dönüşümü: art/README.md).
-- 2) Bu dosyanın tamamını komut satırına (View > Command Bar) yapıştırıp çalıştırın.
-- 3) ReplicatedStorage.Assets altında oluşan her modeli assets/Projectiles ya da assets/Effects'e <ad>.rbxm olarak kaydedin.
local MODELS = {
	BloodShot = {
		Folder = "Projectiles",
		Size = Vector3.new(0.964, 0.964, 5.836),
		Center = Vector3.new(0, 0, 2.19),
	},
	EchoArrow = {
		Folder = "Projectiles",
		Size = Vector3.new(1.988, 2.012, 16.24),
		Center = Vector3.new(0.02, 0.008, 5.5),
	},
	TwinBullet = { Folder = "Projectiles", Size = Vector3.new(1.111, 1.116, 4.35), Center = Vector3.new(0, 0, 1.125) },
	TwinBulletRed = {
		Folder = "Projectiles",
		Size = Vector3.new(1.111, 1.116, 4.35),
		Center = Vector3.new(0, 0, 1.125),
	},
	VirtueBullet = {
		Folder = "Projectiles",
		Size = Vector3.new(0.763, 0.768, 2.828),
		Center = Vector3.new(-0.006, -0.004, 0.731),
	},
	SinBullet = {
		Folder = "Projectiles",
		Size = Vector3.new(0.763, 0.768, 2.828),
		Center = Vector3.new(-0.006, -0.004, 0.731),
	},
	TwinFlash = {
		Folder = "Effects",
		Size = Vector3.new(1.305, 1.3, 1.743),
		Center = Vector3.new(-0.032, -0.081, -0.649),
	},
	TwinFlashRed = {
		Folder = "Effects",
		Size = Vector3.new(1.305, 1.3, 1.743),
		Center = Vector3.new(-0.032, -0.081, -0.649),
	},
	TwinHit = {
		Folder = "Effects",
		Size = Vector3.new(2.448, 2.501, 0.801),
		Center = Vector3.new(-0.062, 0.045, 0.154),
		Lift = 2.5,
	},
	TwinHitRed = {
		Folder = "Effects",
		Size = Vector3.new(2.448, 2.501, 0.801),
		Center = Vector3.new(-0.062, 0.045, 0.154),
		Lift = 2.5,
	},
	HornetStinger = {
		Folder = "Projectiles",
		Size = Vector3.new(0.909, 0.955, 5.266),
		Center = Vector3.new(-0.005, -0.038, 0.733),
	},
	HornetHit = {
		Folder = "Effects",
		Size = Vector3.new(2.464, 2.642, 0.957),
		Center = Vector3.new(-0.085, -0.049, 0.213),
		Lift = 2.5,
	},
	RaikoRocket = { Folder = "Projectiles", Size = Vector3.new(2.418, 2.418, 6.859), Center = Vector3.new(0, 0, 0.31) },
	RaikoBlast = {
		Folder = "Effects",
		Size = Vector3.new(14.281, 5.948, 14.899),
		Center = Vector3.new(-0.216, 1.924, -0.338),
		Radius = 7,
	},
	Longinus = { Folder = "Projectiles", Size = Vector3.new(3.1, 2.408, 12.213), Center = Vector3.new(0, 0.033, 0.198) },
	LonginusSpin = { Folder = "Projectiles", Size = Vector3.new(8.477, 0.496, 8.8), Center = Vector3.new(-0.08, 0, 0) },
	SpearBurst = {
		Folder = "Effects",
		Size = Vector3.new(7.496, 7.38, 3.379),
		Center = Vector3.new(0.019, -0.037, -0.821),
		Lift = 2.7,
	},
	SpearRing = { Folder = "Effects", Size = Vector3.new(4.4, 4.4, 0.8), Center = Vector3.new(0, 0, 0.24), Lift = 2.7 },
	DivineRupture = {
		Folder = "Projectiles",
		Size = Vector3.new(3.318, 2.408, 12.213),
		Center = Vector3.new(0, 0.033, 0.198),
	},
	RuptureSpin = {
		Folder = "Projectiles",
		Size = Vector3.new(8.477, 0.608, 8.84),
		Center = Vector3.new(-0.08, 0, 0.02),
	},
	SpearBurstGold = {
		Folder = "Effects",
		Size = Vector3.new(9.37, 9.225, 4.223),
		Center = Vector3.new(0.024, -0.046, -1.026),
		Lift = 2.7,
	},
	SpearRingGold = { Folder = "Effects", Size = Vector3.new(5.5, 5.5, 1), Center = Vector3.new(0, 0, 0.3), Lift = 2.7 },
	RuptureSlash = {
		Folder = "Projectiles",
		Size = Vector3.new(9, 0.512, 6.138),
		Center = Vector3.new(0, -0.006, 0.769),
	},
	EnumaThrust = {
		Folder = "Projectiles",
		Size = Vector3.new(3.654, 3.178, 9.204),
		Center = Vector3.new(0.161, 0.131, -0.198),
	},
	ElishThrust = {
		Folder = "Projectiles",
		Size = Vector3.new(4.055, 3.449, 9.787),
		Center = Vector3.new(-0.015, 0.322, 0.093),
	},
	ElishBeam = { Folder = "Projectiles", Size = Vector3.new(3.902, 3.243, 48), Center = Vector3.new(-0.069, 0.121, 0) },
	ElishTrail = { Folder = "Projectiles", Size = Vector3.new(2.579, 0.989, 340), Center = Vector3.new(0.04, 0.505, 0) },
	EnumaWeapon = { Folder = "Effects", Size = Vector3.new(2.1, 2.198, 10.992), Center = Vector3.new(0, 0.05, -0.909) },
	ElishWeapon = {
		Folder = "Effects",
		Size = Vector3.new(2.442, 2.31, 10.992),
		Center = Vector3.new(-0.017, -0.006, -0.909),
	},
	EnumaMuzzle = {
		Folder = "Effects",
		Size = Vector3.new(4.974, 4.964, 2.896),
		Center = Vector3.new(0.107, -0.031, 0.066),
	},
	ElishMuzzle = {
		Folder = "Effects",
		Size = Vector3.new(7.106, 7.092, 4.138),
		Center = Vector3.new(0.153, -0.045, 0.094),
	},
	EnumaHit = {
		Folder = "Effects",
		Size = Vector3.new(5.593, 5.267, 2.254),
		Center = Vector3.new(-0.014, 0.143, -0.468),
		Lift = 2.7,
	},
	ElishHit = {
		Folder = "Effects",
		Size = Vector3.new(5.593, 5.267, 2.254),
		Center = Vector3.new(-0.014, 0.143, -0.468),
		Lift = 2.7,
	},
	Icicle = { Folder = "Projectiles", Size = Vector3.new(1.14, 0.911, 8.7), Center = Vector3.new(0, 0, 1.49) },
	Kunai = {
		Folder = "Projectiles",
		Size = Vector3.new(0.598, 0.234, 3.684),
		Center = Vector3.new(0, 0, 0.618),
		Stretch = Vector3.new(1.3, 1.3, 1.3),
	},
	LavaBall = {
		Folder = "Projectiles",
		Size = Vector3.new(1.99, 1.99, 4.711),
		Center = Vector3.new(-0.01, -0.026, 1.434),
	},
	LavaShard = {
		Folder = "Projectiles",
		Size = Vector3.new(0.738, 0.776, 2.48),
		Center = Vector3.new(-0.039, 0, 0.581),
	},
	QuincyArrow = {
		Folder = "Projectiles",
		Size = Vector3.new(0.506, 1.242, 16.24),
		Center = Vector3.new(0.009, 0, 5.5),
	},
	Shuriken = {
		Folder = "Projectiles",
		Size = Vector3.new(2.032, 0.228, 2.281),
		Center = Vector3.new(0, 0, 0),
		Stretch = Vector3.new(1.3, 1.3, 1.3),
	},
	AquaWave = {
		Folder = "Effects",
		Size = Vector3.new(7.048, 3.163, 4.42),
		Center = Vector3.new(-0.014, 1.595, 1.02),
		Radius = 3.5,
	},
	ArcSlash = {
		Folder = "Effects",
		Size = Vector3.new(11.848, 0.2, 9.096),
		Center = Vector3.new(3.176, 0.1, 4.548),
		Radius = 8.5,
		Lift = 2.6,
	},
	ArrowEcho = {
		Folder = "Effects",
		Size = Vector3.new(7.262, 7.262, 0.469),
		Center = Vector3.new(0, 0, 0.055),
		Lift = 3,
	},
	BloodNova = {
		Folder = "Effects",
		Size = Vector3.new(7.92, 4.426, 7.999),
		Center = Vector3.new(0, 2.253, 0),
		Radius = 4,
	},
	BloodStar = {
		Folder = "Effects",
		Size = Vector3.new(4.356, 1.884, 4.356),
		Center = Vector3.new(0, 0.236, 0),
		Radius = 4,
		Lift = 4,
	},
	BlossomBlade = {
		Folder = "Effects",
		Size = Vector3.new(5.39, 1.923, 12.326),
		Center = Vector3.new(1.646, 0.201, 2.514),
		Radius = 2.75,
	},
	BlossomInner = {
		Folder = "Effects",
		Size = Vector3.new(3.611, 2.051, 6.939),
		Center = Vector3.new(-0.628, 0.162, 1.278),
		Radius = 2.75,
	},
	FireBurst = {
		Folder = "Effects",
		Size = Vector3.new(1.782, 0.989, 1.221),
		Center = Vector3.new(-0.028, 0.494, 0.041),
		Radius = 1,
	},
	FireTrail = {
		Folder = "Effects",
		Size = Vector3.new(1.933, 0.164, 1),
		Center = Vector3.new(-0.017, 0.082, 0),
		Radius = 1,
	},
	IceTrail = { Folder = "Effects", Size = Vector3.new(12, 1.866, 12), Center = Vector3.new(0, 0.947, 0), Radius = 6 },
	LavaBurst = {
		Folder = "Effects",
		Size = Vector3.new(9.584, 6.451, 9.527),
		Center = Vector3.new(0.037, 3.053, 0.047),
		Radius = 4.75,
	},
	LavaPool = {
		Folder = "Effects",
		Size = Vector3.new(9.568, 0.592, 9.518),
		Center = Vector3.new(0.049, 0.329, -0.19),
		Radius = 4.75,
	},
	Lightning = {
		Folder = "Effects",
		Size = Vector3.new(2.346, 9.2, 2.135),
		Center = Vector3.new(-0.038, 4.6, -0.017),
		Lift = 0,
	},
	MoonSlash = {
		Folder = "Effects",
		Size = Vector3.new(12.581, 0.719, 12.581),
		Center = Vector3.new(0, 0.124, 0),
		Radius = 6.3,
		Lift = 2.5,
	},
	PetalBlade = {
		Folder = "Effects",
		Size = Vector3.new(1.478, 1.467, 4.052),
		Center = Vector3.new(-0.102, 0, -0.051),
		Radius = 2,
	},
	SandTornado = {
		Folder = "Effects",
		Size = Vector3.new(8.159, 8.42, 7.379),
		Center = Vector3.new(0.429, 4.261, -0.334),
		Radius = 4,
	},
	StormCloud = {
		Folder = "Effects",
		Size = Vector3.new(6.3, 2.522, 4),
		Center = Vector3.new(0.05, 0.854, 0),
		Radius = 4,
		Lift = 9,
	},
	TsunamiWave = {
		Folder = "Effects",
		Size = Vector3.new(40, 10.598, 12.818),
		Center = Vector3.new(0, 5.323, 2.39),
		Radius = 20,
		Stretch = Vector3.new(1, 0.42, 0.65), -- 40 stud geniş kalır, karakter boyunda (4,5 stud)
	},
	DesertStorm = {
		Folder = "Effects",
		Size = Vector3.new(8.49, 8.42, 8.282),
		Center = Vector3.new(0.264, 4.261, -0.071),
		Radius = 4,
		Stretch = Vector3.new(0.85, 0.6, 0.85),
	},
	FireTongues = {
		Folder = "Effects",
		Size = Vector3.new(1.504, 1.113, 0.97),
		Center = Vector3.new(-0.055, 0.504, -0.002),
		Radius = 1,
	},
	LightImpact = {
		Folder = "Effects",
		Size = Vector3.new(5.853, 5.904, 1.267),
		Center = Vector3.new(-0.409, 0.109, 0.074),
		Lift = 3,
	},
	QuincyDraw = { Folder = "Effects", Size = Vector3.new(0.506, 1.242, 5.24), Center = Vector3.new(0.009, 0, 0) },
	EchoDraw = { Folder = "Effects", Size = Vector3.new(1.988, 2.012, 5.24), Center = Vector3.new(0.02, 0.008, 0) },
	LightCharge = {
		Folder = "Effects",
		Size = Vector3.new(2.296, 2.55, 1.33),
		Center = Vector3.new(0.111, -0.106, 0.135),
	},
	EchoCharge = {
		Folder = "Effects",
		Size = Vector3.new(2.804, 2.55, 1.536),
		Center = Vector3.new(-0.142, -0.106, 0.032),
	},
	LightningArc = {
		Folder = "Effects",
		Size = Vector3.new(0.732, 0.729, 1.076),
		Center = Vector3.new(-0.123, 0.075, 0.011),
		Radius = 1,
		Lift = 2.3,
	},
	LightningRing = { Folder = "Effects", Size = Vector3.new(2, 0.04, 2), Center = Vector3.new(0, 0.03, 0), Radius = 1 },
	LightningSparks = {
		Folder = "Effects",
		Size = Vector3.new(1.626, 0.774, 1.813),
		Center = Vector3.new(-0.022, 0.591, 0.07),
		Radius = 1,
	},
	LightningContact = {
		Folder = "Effects",
		Size = Vector3.new(2.536, 1.45, 2.242),
		Center = Vector3.new(-0.118, 0.652, 0),
	},
	IceImpact = { Folder = "Effects", Size = Vector3.new(2.767, 2.365, 2.821), Center = Vector3.new(0.063, 1.222, 0) },
	BloodSpark = {
		Folder = "Effects",
		Size = Vector3.new(2.978, 2.579, 0.606),
		Center = Vector3.new(0, 0, 0.399),
		Lift = 2.5,
	},
}
-- Kaynak sahnelerde renkler ışıktan etkilenmez ("FX | Unlit"). Neon aynı işi görür; açık tonlar Bloom'la beyaza
-- patlamasın diye parça rengi kısılır (köşe renkleri bununla çarpılır).
-- Osman'ın render'larıyla oyunda karşılaştırılan değerler: sıcak renkler 0.5'te doğru, soğuklar daha parlak ister.
local DEFAULT_BRIGHTNESS = 0.5
local BRIGHTNESS = {
	Kunai = 0.9,
	QuincyArrow = 1,
	LightningSparks = 0.8,
	EchoDraw = 1,
	QuincyDraw = 1,
	EchoArrow = 1,
	StormCloud = 0.75, -- çakarken beyaza açılır (istemci)
	Shuriken = 0.7,
	Icicle = 0.7,
	LightCharge = 0.7,
	EchoCharge = 0.7,
	BloodShot = 0.65,
	BloodStar = 0.6,
	EnumaThrust = 0.65,
	ElishThrust = 0.65,
	ElishBeam = 0.65,
	ElishTrail = 0.55,
	EnumaWeapon = 0.95,
	ElishWeapon = 0.95,
	EnumaMuzzle = 0.6,
	ElishMuzzle = 0.6,
	EnumaHit = 0.6,
	ElishHit = 0.6,
	Longinus = 0.65,
	LonginusSpin = 0.65,
	SpearBurst = 0.6,
	SpearRing = 0.6,
	DivineRupture = 0.65,
	RuptureSpin = 0.65,
	SpearBurstGold = 0.6,
	SpearRingGold = 0.6,
	RuptureSlash = 0.65,
	RaikoRocket = 0.95,
	RaikoBlast = 0.6,
	HornetStinger = 0.7,
	HornetHit = 0.6,
	TwinBullet = 0.6,
	TwinBulletRed = 0.6,
	VirtueBullet = 0.6,
	SinBullet = 0.6,
	TwinFlash = 0.6,
	TwinFlashRed = 0.6,
	TwinHit = 0.6,
	TwinHitRed = 0.6,
	IceTrail = 0.9,
	SandTornado = 0.9,
	DesertStorm = 0.9,
	LavaPool = 0.4,
	AquaWave = 0.85,
	TsunamiWave = 0.85,
}
local assets = game.ReplicatedStorage:FindFirstChild("Assets") or Instance.new("Folder")
assets.Name = "Assets"
assets.Parent = game.ReplicatedStorage
local MATTE = {
	StormCloud = true,
	IceTrail = true,
	SandTornado = true,
	DesertStorm = true,
	AquaWave = true,
	TsunamiWave = true,
	RaikoRocket = true,
	EnumaWeapon = true,
	ElishWeapon = true,
} -- parlamayan modeller
local function setup(part, size, center, name)
	part.Size = size
	part.CFrame = CFrame.new(center)
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Material = if MATTE[name] then Enum.Material.SmoothPlastic else Enum.Material.Neon
end
-- Eksik ya da boyu orantısız mesh'te nil döner.
local function meshOf(source, size, name)
	local mesh = source and (if source:IsA("MeshPart") then source else source:FindFirstChildWhichIsA("MeshPart", true))
	if not mesh then
		warn("[silah] içe aktarılmamış: " .. name)
		return nil
	end
	local ratio = mesh.Size / size
	if math.max(ratio.X, ratio.Y, ratio.Z) > 1.05 * math.min(ratio.X, ratio.Y, ratio.Z) then
		warn("[silah] eksenler beklenenden farklı, elle bakın: " .. name)
	end
	local copy = mesh:Clone()
	copy:ClearAllChildren()
	copy.DoubleSided = true
	local bright = BRIGHTNESS[name] or DEFAULT_BRIGHTNESS
	copy.Color = Color3.new(bright, bright, bright)
	return copy
end
for name, spec in MODELS do
	local source = workspace:FindFirstChild(name)
	local model = Instance.new("Model")
	model.Name = name
	local root = meshOf(source, spec.Size, name)
	if not root then
		continue
	end
	local stretch = spec.Stretch or Vector3.one
	setup(root, spec.Size * stretch, spec.Center * stretch, name)
	root.PivotOffset = CFrame.new(-spec.Center * stretch)
	local folder = assets:FindFirstChild(spec.Folder) or Instance.new("Folder")
	folder.Name = spec.Folder
	folder.Parent = assets
	local old = folder:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	root.Name = "Root"
	root.Parent = model
	model.PrimaryPart = root
	model:SetAttribute("Radius", spec.Radius)
	model:SetAttribute("Lift", spec.Lift)
	model.Parent = folder
	source:Destroy()
end
print("[silah] bitti")
