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
		Size = Vector3.new(2.463, 2.642, 0.957),
		Center = Vector3.new(-0.085, -0.049, 0.213),
		Lift = 2.5,
	},
	RaikoRocket = { Folder = "Projectiles", Size = Vector3.new(2.418, 2.418, 6.859), Center = Vector3.new(0, 0, 0.31) },
	RaikoBlast = {
		Folder = "Effects",
		Size = Vector3.new(14.281, 5.948, 14.897),
		Center = Vector3.new(-0.216, 1.924, -0.337),
		Radius = 7,
	},
	Longinus = { Folder = "Projectiles", Size = Vector3.new(3.1, 2.408, 12.21), Center = Vector3.new(0, 0.033, 0.199) },
	LonginusBack = {
		Folder = "Projectiles",
		Size = Vector3.new(3.1, 1.484, 13.973),
		Center = Vector3.new(0, -0.041, 1.486),
	},
	SpearBurst = {
		Folder = "Effects",
		Size = Vector3.new(7.495, 7.379, 3.361),
		Center = Vector3.new(0.019, -0.037, -0.812),
		Lift = 2.7,
	},
	SpearRing = { Folder = "Effects", Size = Vector3.new(4.4, 4.4, 0.8), Center = Vector3.new(0, 0, 0.24), Lift = 2.7 },
	DivineRupture = {
		Folder = "Projectiles",
		Size = Vector3.new(3.31, 2.402, 12.212),
		Center = Vector3.new(-0.004, 0.036, 0.198),
	},
	RuptureBack = {
		Folder = "Projectiles",
		Size = Vector3.new(3.31, 1.484, 13.973),
		Center = Vector3.new(-0.004, -0.041, 1.486),
	},
	SpearBurstGold = {
		Folder = "Effects",
		Size = Vector3.new(9.369, 9.224, 4.2),
		Center = Vector3.new(0.024, -0.046, -1.015),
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
		Size = Vector3.new(3.42, 3.019, 9.202),
		Center = Vector3.new(0.044, 0.107, -0.199),
	},
	ElishThrust = {
		Folder = "Projectiles",
		Size = Vector3.new(3.731, 3.2, 9.786),
		Center = Vector3.new(-0.069, 0.198, 0.093),
	},
	ElishBeam = { Folder = "Projectiles", Size = Vector3.new(3.338, 2.441, 48), Center = Vector3.new(-0.039, 0.297, 0) },
	ElishTrail = {
		Folder = "Projectiles",
		Size = Vector3.new(4.018, 2.24, 340),
		Center = Vector3.new(0.095, 1.105, 0),
	},
	EnumaWeapon = {
		Folder = "Effects",
		Size = Vector3.new(1.578, 1.666, 7.987),
		Center = Vector3.new(0, 0.038, -0.861),
	},
	ElishWeapon = {
		Folder = "Effects",
		Size = Vector3.new(1.851, 1.751, 7.987),
		Center = Vector3.new(-0.013, -0.005, -0.861),
	},
	EnumaMuzzle = {
		Folder = "Effects",
		Size = Vector3.new(4.001, 3.972, 2.236),
		Center = Vector3.new(0.112, 0.007, 0.017),
	},
	ElishMuzzle = {
		Folder = "Effects",
		Size = Vector3.new(5.685, 5.575, 3.175),
		Center = Vector3.new(0.122, 0.011, 0.007),
	},
	EnumaHit = {
		Folder = "Effects",
		Size = Vector3.new(5.589, 5.263, 2.254),
		Center = Vector3.new(-0.012, 0.143, -0.468),
		Lift = 2.7,
	},
	ElishHit = {
		Folder = "Effects",
		Size = Vector3.new(5.589, 5.263, 2.238),
		Center = Vector3.new(-0.012, 0.143, -0.46),
		Lift = 2.7,
	},
	ShearBladeR = {
		Folder = "Effects",
		Size = Vector3.new(3.917, 0.96, 15.566),
		Center = Vector3.new(-0.738, -0.3, -1.717),
	},
	ShearBladeL = {
		Folder = "Effects",
		Size = Vector3.new(3.917, 1.53, 15.566),
		Center = Vector3.new(0.738, 0.015, -1.717),
	},
	ShearSweepR = {
		Folder = "Effects",
		Size = Vector3.new(8.476, 0.23, 6.679),
		Center = Vector3.new(4.238, 0.015, -6.261),
	},
	ShearSweepL = {
		Folder = "Effects",
		Size = Vector3.new(8.476, 0.23, 6.679),
		Center = Vector3.new(-4.238, 0.015, -6.261),
	},
	ShearArc = { Folder = "Effects", Size = Vector3.new(19.388, 0.193, 9.356), Center = Vector3.new(0, 0, -5.016) },
	ShearSnip = { Folder = "Effects", Size = Vector3.new(5.2, 1.478, 10), Center = Vector3.new(0, 0.319, -0.4) },
	BloodBladeR = {
		Folder = "Effects",
		Size = Vector3.new(3.744, 0.74, 15.431),
		Center = Vector3.new(-0.421, -0.3, -1.784),
	},
	BloodBladeL = {
		Folder = "Effects",
		Size = Vector3.new(3.751, 1.88, 15.432),
		Center = Vector3.new(0.424, 0, -1.784),
	},
	BloodGlowR = {
		Folder = "Effects",
		Size = Vector3.new(1.564, 0.72, 7.43),
		Center = Vector3.new(0.236, -0.3, -5.621),
	},
	BloodGlowL = {
		Folder = "Effects",
		Size = Vector3.new(1.564, 0.72, 7.43),
		Center = Vector3.new(-0.236, 0.3, -5.621),
	},
	BloodSweepR = {
		Folder = "Effects",
		Size = Vector3.new(8.476, 0.23, 6.679),
		Center = Vector3.new(4.238, 0.015, -6.261),
	},
	BloodSweepL = {
		Folder = "Effects",
		Size = Vector3.new(8.476, 0.23, 6.679),
		Center = Vector3.new(-4.238, 0.015, -6.261),
	},
	BloodArc = { Folder = "Effects", Size = Vector3.new(19.388, 0.193, 9.356), Center = Vector3.new(0, 0, -5.016) },
	BloodSnip = { Folder = "Effects", Size = Vector3.new(5.2, 1.472, 10), Center = Vector3.new(0, 0.316, -0.4) },
	Bleed = {
		Folder = "Effects",
		Size = Vector3.new(4.201, 1.914, 4.85),
		Center = Vector3.new(-0.049, 0.877, -0.017),
		Radius = 2.5,
	},
	HeavenSpear = { Folder = "Effects", Size = Vector3.new(1.29, 1.29, 5.12), Center = Vector3.new(0, 0, 1.56) },
	HeavenChain = {
		Folder = "Effects",
		Size = Vector3.new(0.863, 0.691, 5.769),
		Center = Vector3.new(-0.122, 0.002, 2.499),
	},
	HeavenTrail = {
		Folder = "Effects",
		Size = Vector3.new(9.397, 0.156, 6.583),
		Center = Vector3.new(-4.698, 0, -6.709),
	},
	ChanceSpear = { Folder = "Effects", Size = Vector3.new(1.29, 1.29, 5.13), Center = Vector3.new(0, 0, 1.565) },
	ChanceChain = {
		Folder = "Effects",
		Size = Vector3.new(0.868, 0.706, 5.759),
		Center = Vector3.new(-0.124, 0.006, 2.494),
	},
	ChanceTrail = {
		Folder = "Effects",
		Size = Vector3.new(10.5, 1.03, 12.732),
		Center = Vector3.new(-5.25, 0.182, -3.621),
	},
	ChanceGlow = {
		Folder = "Effects",
		Size = Vector3.new(0.96, 0.25, 3.346),
		Center = Vector3.new(0.061, 0.089, 0.685),
	},
	LonginusHeld = { Folder = "Effects", Size = Vector3.new(3.1, 0.913, 11.804), Center = Vector3.new(0, 0, 0.401) },
	RuptureHeld = {
		Folder = "Effects",
		Size = Vector3.new(3.31, 0.913, 11.804),
		Center = Vector3.new(-0.004, 0, 0.401),
	},
	DesertDust = {
		Folder = "Effects",
		Size = Vector3.new(2.04, 0.705, 1.993),
		Center = Vector3.new(0.011, 0.386, -0.04),
		Radius = 1,
	},
	BloodNova = {
		Folder = "Effects",
		Size = Vector3.new(6.122, 5.872, 5.627),
		Center = Vector3.new(0.14, 0.082, -0.527),
		Radius = 4,
		Lift = 2.7,
	},
	SunAxe = { Folder = "Projectiles", Size = Vector3.new(0.701, 5.647, 3.733), Center = Vector3.new(0, -0.838, 0) },
	PrideAxe = {
		Folder = "Projectiles",
		Size = Vector3.new(0.776, 5.897, 3.748),
		Center = Vector3.new(0, -0.259, -0.384),
	},
	BlossomBlade = {
		Folder = "Effects",
		Size = Vector3.new(22.374, 2.826, 20.98),
		Center = Vector3.new(0.48, -0.264, -0.261),
	},
	PoisonMark = {
		Folder = "Effects",
		Size = Vector3.new(4.418, 2.987, 4.263),
		Center = Vector3.new(0.153, 1.384, -0.232),
		Radius = 2.5,
	},
	TsunamiWave = {
		Folder = "Effects",
		Size = Vector3.new(40.493, 5.953, 9.679),
		Center = Vector3.new(0.013, 2.977, -0.481),
		Radius = 20,
	},
	TsunamiRoll = {
		Folder = "Effects",
		Size = Vector3.new(37.2, 3.105, 3.04),
		Center = Vector3.new(0, 0.048, -0.005),
		Radius = 20,
	},
	TsunamiFoam = {
		Folder = "Effects",
		Size = Vector3.new(32.104, 3.844, 4.047),
		Center = Vector3.new(-0.244, 2.733, 1.42),
		Radius = 20,
	},
	TsunamiSpray = {
		Folder = "Effects",
		Size = Vector3.new(31.69, 3.988, 3.554),
		Center = Vector3.new(0.531, 6.119, -3.331),
		Radius = 20,
	},
	TsunamiWake = {
		Folder = "Effects",
		Size = Vector3.new(34.522, 0.144, 5.365),
		Center = Vector3.new(-0.25, 0.03, 0.206),
		Radius = 20,
	},
	AquaWave = {
		Folder = "Effects",
		Size = Vector3.new(7.31, 3.465, 4.658),
		Center = Vector3.new(0, 1.733, -0.336),
		Radius = 3.5,
	},
	AquaRoll = {
		Folder = "Effects",
		Size = Vector3.new(6.51, 1.814, 1.718),
		Center = Vector3.new(0, -0.056, -0.068),
		Radius = 3.5,
	},
	AquaFoam = {
		Folder = "Effects",
		Size = Vector3.new(5.389, 1.888, 1.732),
		Center = Vector3.new(-0.064, 1.458, 0.61),
		Radius = 3.5,
	},
	AquaSpray = {
		Folder = "Effects",
		Size = Vector3.new(4.857, 2.365, 1.871),
		Center = Vector3.new(0.083, 3.353, -1.684),
		Radius = 3.5,
	},
	AquaWake = {
		Folder = "Effects",
		Size = Vector3.new(6.313, 0.119, 2.954),
		Center = Vector3.new(-0.301, 0.03, 0.246),
		Radius = 3.5,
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
	BloodStar = {
		Folder = "Effects",
		Size = Vector3.new(4.356, 1.884, 4.356),
		Center = Vector3.new(0, 0.236, 0),
		Radius = 4,
		Lift = 2.7,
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
		Radius = 3.2, -- görsel vuruş alanından biraz iri (Osman)
	},
	StormCloud = {
		Folder = "Effects",
		Size = Vector3.new(6.3, 2.522, 4),
		Center = Vector3.new(0.05, 0.854, 0),
		Radius = 4,
		Lift = 9,
	},
	DesertStorm = {
		Folder = "Effects",
		Size = Vector3.new(8.49, 8.42, 8.282),
		Center = Vector3.new(0.264, 4.261, -0.071),
		Radius = 4,
		Stretch = Vector3.new(1, 0.78, 1),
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
	BloodStar = 0.6,
	TsunamiWave = 0.95,
	TsunamiRoll = 0.95,
	TsunamiFoam = 1,
	TsunamiSpray = 1,
	TsunamiWake = 0.95,
	AquaWave = 0.95,
	AquaRoll = 0.95,
	AquaFoam = 1,
	AquaSpray = 1,
	AquaWake = 0.95,
	PoisonMark = 0.65,
	DesertDust = 0.95,
	BloodNova = 0.95,
	SunAxe = 0.95,
	PrideAxe = 0.95,
	HeavenSpear = 0.95,
	HeavenChain = 0.95,
	HeavenTrail = 0.55,
	ChanceSpear = 0.95,
	ChanceChain = 0.95,
	ChanceTrail = 0.55,
	ChanceGlow = 0.75,
	LonginusHeld = 0.65,
	RuptureHeld = 0.65,
	ShearBladeR = 0.95,
	ShearBladeL = 0.95,
	ShearSweepR = 0.6,
	ShearSweepL = 0.6,
	ShearArc = 0.6,
	ShearSnip = 0.6,
	BloodBladeR = 0.95,
	BloodBladeL = 0.95,
	BloodGlowR = 0.75,
	BloodGlowL = 0.75,
	BloodSweepR = 0.6,
	BloodSweepL = 0.6,
	BloodArc = 0.6,
	BloodSnip = 0.6,
	Bleed = 0.7,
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
	LonginusBack = 0.65,
	SpearBurst = 0.6,
	SpearRing = 0.6,
	DivineRupture = 0.65,
	RuptureBack = 0.65,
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
}
-- Renk çarpanı (parlaklık yerine): yüklenmiş mesh'in rengini değiştirir.
local TINT = {
	BloodShot = Color3.new(0.48, 0.16, 0.32), -- bordo, mat (Osman)
	BloodSpark = Color3.new(0.46, 0.08, 0.15),
	BloodStar = Color3.new(0.5, 0.14, 0.32),
	DesertStorm = Color3.new(1, 0.74, 0.56), -- evrim: kızıl kum
}
local assets = game.ReplicatedStorage:FindFirstChild("Assets") or Instance.new("Folder")
assets.Name = "Assets"
assets.Parent = game.ReplicatedStorage
local MATTE = {
	BloodShot = true,
	BloodSpark = true,
	BloodStar = true,
	BloodNova = true,
	TsunamiWave = true,
	TsunamiRoll = true,
	TsunamiFoam = true,
	TsunamiSpray = true,
	TsunamiWake = true,
	DesertDust = true,
	SunAxe = true,
	PrideAxe = true,
	StormCloud = true,
	IceTrail = true,
	SandTornado = true,
	DesertStorm = true,
	AquaWave = true,
	AquaRoll = true,
	AquaFoam = true,
	AquaSpray = true,
	AquaWake = true,
	RaikoRocket = true,
	EnumaWeapon = true,
	HeavenSpear = true,
	HeavenChain = true,
	ChanceSpear = true,
	ChanceChain = true,
	ShearBladeR = true,
	ShearBladeL = true,
	BloodBladeR = true,
	BloodBladeL = true,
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
	copy.Color = TINT[name] or Color3.new(bright, bright, bright)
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
