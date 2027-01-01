--!strict
-- Mermi ve alan efekti görselleri. Sadece görsel: hasarı sunucu hesaplar, istemci hiçbir şey göndermez.
--
--   * Mermi: sunucu doğum anını, yönü, hızı ve menzili bir kez gönderir; istemci düz çizgide
--     kendisi ilerletir. Delme hakkı dolup erken biten mermi için sunucu "bitti" gönderir.
--   * Efekt: modeli dik durur, verilen yöne bakar ve vuruş alanına göre büyür (Config/Visuals'taki model kuralları);
--     model yoksa yerde genişleyip solan bir disk. Dalga, hortum ve bulut sunucunun verdiği hızla kayar.
--   * Yörünge (Petal Blades): aynı parçalar oyuncunun çevresinde kesintisiz döner; sunucu ayarları ve açıyı yeniler.
--   * Tüm modeller Init'te havuza alınır; oyun sırasında Instance yaratılmaz.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local ProjectileProtocol = require(ReplicatedStorage.Shared.Net.ProjectileProtocol)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local ArrowCharge = require(script.Parent.Parent.Util.ArrowCharge)
local ArchwizardVFX = require(script.Parent.Parent.Util.ArchwizardVFX)
local BlastGodVFX = require(script.Parent.Parent.Util.BlastGodVFX)
local DevilChildVFX = require(script.Parent.Parent.Util.DevilChildVFX)
local HalfColdVFX = require(script.Parent.Parent.Util.HalfColdVFX)
local SoulVfxKit = require(script.Parent.Parent.Util.SoulVfxKit)
local StrongestVFX = require(script.Parent.Parent.Util.StrongestVFX)
local ThunderclapVFX = require(script.Parent.Parent.Util.ThunderclapVFX)
local ChainSpear = require(script.Parent.Parent.Util.ChainSpear)
local HeldSpear = require(script.Parent.Parent.Util.HeldSpear)
local RecoilWeapon = require(script.Parent.Parent.Util.RecoilWeapon)
local ShearCut = require(script.Parent.Parent.Util.ShearCut)
local EffectLayers = require(script.Parent.Parent.Util.EffectLayers)
local EffectMotion = require(script.Parent.Parent.Util.EffectMotion)
local InsectPillarVFX = require(script.Parent.Parent.Util.InsectPillarVFX)
local CrowNinjaVFX = require(script.Parent.Parent.Util.CrowNinjaVFX)
local FlamePillarVFX = require(script.Parent.Parent.Util.FlamePillarVFX)
local GodspeedVFX = require(script.Parent.Parent.Util.GodspeedVFX)
local PirateHunterVFX = require(script.Parent.Parent.Util.PirateHunterVFX)
local LovePillarVFX = require(script.Parent.Parent.Util.LovePillarVFX)
local PrinceVFX = require(script.Parent.Parent.Util.PrinceVFX)
local SoulMesh = require(script.Parent.Parent.Util.SoulMesh)
local ModelTemplate = require(script.Parent.Parent.Util.ModelTemplate)
local Sfx = require(script.Parent.Parent.Util.Sfx)
local TelegraphRenderer = require(script.Parent.Parent.Util.TelegraphRenderer)
local MobRenderer = require(script.Parent.MobRenderer)

type Pool = {
	Free: { BasePart },
	FreeCount: number,
	Offset: CFrame, -- pivot -> Root
	Placeholder: boolean,
	Size: Vector3, -- Root'un modeldeki boyu
	Radius: number?, -- modelin yapıldığı yarıçap ("Radius" niteliği); yoksa model büyütülmez
	Color: Color3,
	All: { BasePart }, -- havuzun bütün kopyaları
	Glow: Color3?, -- ışıyan (Neon) modelin asıl rengi (updateGlow)
	Lift: number, -- modelin zeminden yüksekliği ("Lift" niteliği)
}

type Shot = {
	Id: number,
	Index: number,
	Root: BasePart,
	Pool: Pool,
	X: number,
	Y: number,
	Z: number,
	DirX: number,
	DirZ: number,
	Speed: number,
	Range: number,
	Start: number,
	Rotation: CFrame,
	Heights: { From: number, To: number }?, -- SHOT_HEIGHTS; varsa Y zemindir
	Hold: boolean, -- yerinde durur (HOLD_SHOTS)
	Line: boolean, -- uçmaz: yolunun tamamı yerde bir şerit olarak durur (LINE_SHOTS)
	Spin: number, -- rad/sn (SHOT_SPINS)
	Roll: number, -- rad/sn (SHOT_ROLLS)
	Ring: string?, -- SHOT_RINGS
	RingAt: number, -- sıradaki halkanın yolu (stud)
	Ends: string?, -- SHOT_ENDS
	Beam: boolean, -- BEAM_SHOTS
	Flip: boolean, -- SHOT_FLIPS
	Throw: boolean, -- SHOT_THROWS
	Side: Vector3?, -- şarjdan çıkan okun çıkış yerinin farkı; yolda kapanır
}

type Effect = {
	Index: number,
	Root: BasePart,
	Pool: Pool,
	Position: Vector3,
	Radius: number,
	Start: number,
	-- Oyuncuya bağlı efekt: her karede Anchor'un konumu + (OffsetX, OffsetZ) yerine çizilir.
	Anchor: BasePart?,
	OffsetX: number,
	OffsetZ: number,
	Rotation: CFrame, -- modelin yönü (yer tutucuda FLAT)
	Local: CFrame, -- efekt noktası -> Root (dönüş, ölçekli ofset ve Lift dahil)
	Duration: number, -- sn
	-- Kayan efekt: son kaydın yeri ve hızı. Key: takip numarası (0 = takipsiz).
	Moving: boolean,
	Key: number,
	Net: Vector3,
	Velocity: Vector3,
	Motion: EffectMotion.Motion?, -- büyüme, dönme, sönme (EffectMotion)
	Born: number, -- ilk çizildiği görsel saat (yenilenen efektte Start değişir, bu değişmez)
	Scale: Vector3, -- hareketsiz boyu
	Long: boolean, -- çizgi: Z boyu hareketten etkilenmez
	Flash: number, -- parladığı an (Storm Cloud bulutu); -1 = parlamıyor
	Layers: { EffectLayers.Layer }?, -- ek katmanlar
	Trail: EffectLayers.Trail?, -- yolda bırakılan efekt
	TrailAt: number, -- sıradaki izin yolu (stud)
	Error: Vector3, -- yeni kayıt gelince görselin sıçramaması için kalan fark, zamanla kapanır
}

-- Oyuncunun çevresinde dönen parçalar.
type Orbit = {
	Roots: { BasePart },
	Pool: Pool,
	Anchor: BasePart,
	Y: number,
	Radius: number,
	Angle: number,
	Error: number, -- rad; sunucu açısıyla fark, zamanla kapanır
	Spin: number,
	Count: number,
	OrbitRadius: number,
	OrbitTarget: number, -- son kayıttaki yarıçap; Arm'da OrbitRadius buna yumuşakça gider (büyüyüp küçülen mızrak)
	SecondOrbitRadius: number,
	Seen: number, -- son kaydın geldiği görsel saat
	Local: CFrame, -- model: yaprak noktası -> Root (ölçekli)
	Arm: boolean, -- oyuncudan dışarı uzanır (ORBIT_ARMS)
	Extras: { ChainSpear.Extra }, -- zincir, iz (Util/ChainSpear)
	Tide: { TideLayer }?, -- ORBIT_TIDES
	Turned: number, -- rad; toplam dönüş (sıfırlanmaz: katman hızları farklı)
	Ball: number?, -- küre: zeminden yüksekliği (ORBIT_BALLS)
}

-- Görsel sabitler (denge değil).
local PARK = CFrame.new(0, 5100, 0)
-- Işıyan modellerin rengi run ışığına (Endless Keep, pozlama 1.15) göre ayarlı; pozlaması düşük lobide / antrenman
-- alanında koyu kalıyordu. Ölçüm: pozlama 0'da ~1.25 kat açmak run'daki görüntüye en yakını.
local GLOW_EXPOSURE, GLOW_BOOST = 1.15, 1.25
local ROOT_HEIGHT = 3 -- sunucudaki Y oyuncu kök parçası yüksekliği; zemin bulunamazsa efekt diski bu kadar iner
local GROUND_RAY_UP = 2 -- zemin ışını efekt noktasının bu kadar üstünden başlar (stud)
local GROUND_RAY_DOWN = 12
local GROUND_LIFT = 0.1 -- efekt diski zeminin bu kadar üstünde çizilir
local EFFECT_DURATION = 0.35
local EFFECT_POOL_SIZE = 12
local TRACK_CORRECTION = 12 -- 1/sn; takipli efektte konum farkı bu hızla kapanır
local LINE_DISC_SPACING = 4 -- stud; modeli olmayan çizgi efekti bu aralıkla yer tutucu diskler çizer
local ORBIT_MODEL_HEIGHT = 1.2 -- stud; dönen yaprak modelinin zeminden yüksekliği (alçak: kamerayı kapatmasın)
local ORBIT_WAVE = 0.3 -- stud; dönen yaprak kümeleri dönerken bu kadar alçalıp yükselir
-- Tek halka modeliyle, iç içe katmanlarla çizilen yörüngeler (Blossom Ring yaprak seli): vuruş alanı içten dışa dolar.
-- Size: modelin boyu (dış katman, dış halkanın vuruş kenarına; iç katman, iç halkanınkine oranla), Spin: dönüş hızı çarpanı.
-- Fazladan yaprak (ProjectileCount) sıradaki katmanı ekler.
type TideLayer = { Size: number, Inner: boolean?, Spin: number, Tilt: number }
local ORBIT_TIDES: { [string]: { TideLayer } } = {
	BlossomBlade = {
		{ Size = 1.02, Spin = 0.6, Tilt = 0.05 },
		{ Size = 0.8, Spin = 0.85, Tilt = -0.07 },
		{ Size = 0.98, Inner = true, Spin = -0.8, Tilt = 0.09 },
		{ Size = 0.62, Inner = true, Spin = -1.1, Tilt = -0.12 },
		{ Size = 0.92, Spin = 0.45, Tilt = -0.06 },
		{ Size = 0.7, Spin = 1, Tilt = 0.08 },
	},
}
local TIDE_BASE_LAYERS, TIDE_BASE_COUNT = 4, 10 -- 10 yaprakta 4 katman
local TIDE_HEIGHT = 1.8 -- stud; zeminden
-- Düz modeller: kameraya döner.
local BILLBOARD_EFFECTS: { [string]: boolean } =
	{ ArrowEcho = true, LightImpact = true, BloodSpark = true, TwinHit = true, TwinHitRed = true, HornetHit = true }
-- İstemcinin kendi eklediği efektler (ağdan gelmez, modeli yoksa çizilmez): mermi çıkarken, çizginin ucunda.
local SHOT_FLASHES: { [string]: string } = {
	BloodShot = "BloodSpark",
	QuincyArrow = "LightCharge",
	EchoArrow = "EchoCharge",
	TwinBullet = "TwinFlash",
	TwinBulletRed = "TwinFlashRed",
	VirtueBullet = "TwinFlash",
	SinBullet = "TwinFlashRed",
	Longinus = "SpearBurst",
	DivineRupture = "SpearBurstGold",
}
-- Tek parça uzatılmayan çizgiler: bu boyda (stud) parçalara bölünür, parçalar çizginin başından sonuna sırayla çıkar.
local LINE_PIECES: { [string]: number } = { FireBurst = 4 }
-- Yıldırım (spawnStrike): süreler sn, uzunluklar stud.
local STRIKE_RADIUS = 3.5 -- bundan büyük Radius'lu "Lightning" tam çarpmadır (Thunderbolt); küçüğü sade çizilir (Soul)
local STRIKE_FALL = 0.05 -- yere varması
local AFTER_DELAY = 0.16
local CLOUD_RANGE, CLOUD_LEAD, CLOUD_FLASH = 10, 0.06, 0.25 -- bulut çakmadan CLOUD_LEAD önce parlar
local CHAIN_TIME, CHAIN_RATIO = 0.36, 0.75 -- zincir sırayla atlar, atlamalar giderek hızlanır (toplam en fazla CHAIN_TIME)
local ARC_GROW = 0.06 -- EffectMotion LightningArc.Grow
local ARC_RING = 2.2 -- zincirin çarptığı yerdeki halka
local SPARK_SHARE = 0.75 -- kıvılcımların yayılması / halka
local FLASH_COLOR = Color3.new(1, 1, 1)
local LINE_WAVE_TIME = 0.3 -- sn; dalganın çizginin sonuna varması
local MUZZLE_BLEND = 20 -- stud; şarjdan (oyuncunun yanından) çıkan ok bu yolda sunucudaki çizgisine süzülür
local FLASH_FORWARD = 1.5 -- stud; çıkış parlaması oyuncunun bu kadar önünde
local SHOT_SPINS: { [string]: number } = { Shuriken = 13 } -- rad/sn; dikey eksende dönerek uçan mermiler
-- rad/sn; uçuş ekseninde burgu gibi dönen mermiler
local SHOT_ROLLS: { [string]: number } =
	{ TwinBullet = 18, TwinBulletRed = 18, VirtueBullet = 18, SinBullet = 18, Longinus = 24, DivineRupture = 24 }
-- Uçarken RING_SPACING studda bir arkasında halka bırakan mermiler.
local SHOT_RINGS: { [string]: string } = { Longinus = "SpearRing", DivineRupture = "SpearRingGold" }
local RING_SPACING = 7
-- Yanda duran silahtan (Util/RecoilWeapon) çıkan mermiler. At: parlamanın yeri, From: merminin çıktığı yer; merminin
-- sunucudaki çıkış noktasına göre sağa, yukarı, geriye (stud). Delay: parlama gecikmesi (sn).
type Muzzle = { Flash: string, At: Vector3, From: Vector3, Delay: number }
local SHOT_MUZZLES: { [string]: Muzzle } = {
	EnumaThrust = {
		Flash = "EnumaMuzzle",
		At = Vector3.new(1.6, 0.6, -8.5),
		From = Vector3.new(1.6, 0.6, 0),
		Delay = 0.04,
	},
	ElishBeam = {
		Flash = "ElishMuzzle",
		At = Vector3.new(2.3, 0.8, 12.3),
		From = Vector3.new(2.3, 0.7, 12.5),
		Delay = 0,
	},
}
-- Yolunun sonuna varınca çizilen efekt.
local SHOT_ENDS: { [string]: string } = { EnumaThrust = "EnumaHit", ElishThrust = "ElishHit" }
-- Yerde duran çizgi: { sn, en çarpanı, yükseklik çarpanı }; açılır, alevi parlar, titrer, ömrünün sonunda kapanır.
local LINE_OPEN = { { 0, 0.15, 0.1 }, { 0.06, 1.25, 2.1 }, { 0.13, 1, 1.4 }, { 0.2, 1, 1.1 }, { 0.3, 1, 1 } }
local LINE_CLOSE = 0.4 -- sn
-- Yönüne ters başlayıp ucu yukarıdan aşarak dönen mermiler ve modeli (Effects klasöründen).
local SHOT_FLIPS: { [string]: string } = { LonginusTurn = "LonginusHeld", RuptureTurn = "RuptureHeld" }
-- Oyuncunun yanında belirip kaldırılan, sonra yolunun sonuna taklalar atarak fırlayan silah (Sun Axe). Ömrünün THROW_WINDUP
-- kadarı hazırlık, gerisi uçuş.
local SHOT_THROWS: { [string]: boolean } = { SunAxe = true, PrideAxe = true }
local THROW_WINDUP = 0.36
local THROW_SIDE = Vector3.new(2, 1.9, 0) -- stud; oyuncunun sağında, yukarıda
local THROW_TURNS = 2.25 -- tur
-- sn; baltanın arkasından uzayan çizgiler ilk çizilişte bu kadar bekler (balta fırlayana kadar).
local LINE_DELAYS: { [string]: number } = { FireTrail = 0.14, FireTongues = 0.18 }
local FLIP_TIME, FLIP_HEIGHT = 0.17, 2.6 -- sn, stud
-- Mermi yerine namludan uzanan ışın: BEAM_LENGTH'e Speed ile uzar, parlayıp incelir. Vuruşu sunucudaki mermi verir.
local BEAM_SHOTS: { [string]: boolean } = { ElishBeam = true }
local BEAM_START, BEAM_LENGTH = 14, 110 -- stud; ilk ve en uzun boyu
local BEAM_WIDTHS = { { 0, 0.6 }, { 0.02, 1.7 }, { 0.12, 1.45 }, { 0.2, 0.8 }, { 0.3, 0.03 } } -- sn, kalınlık çarpanı
local HOLD_DISTANCE = 0.3 -- stud; yenilenen sabit efekt bu kadar yakınındakiyle aynı sayılır
-- Aynı anda çok kopyası ekranda duran efektler için daha büyük havuz. PetalBlade: 4 oyuncu x en fazla 12 yaprak.
local EFFECT_POOL_SIZES: { [string]: number } = {
	BlastGodLeap = 1, -- bu üçünü Util/BlastGodVFX kendi parçalarıyla çizer
	HowitzerBlast = 1,
	SweatBlast = 1,
	ChantCircle = 1, -- bu ikisini Util/ArchwizardVFX çizer
	CrimsonExplosion = 1,
	DevilChildCast = 1, -- bu ikisini Util/DevilChildVFX çizer
	HandBloom = 1,
	HalfColdCast = 1, -- bu ikisini Util/HalfColdVFX çizer (küçük FireBloom modeldir)
	IceBloom = 1,
	StrongestCast = 1, -- bu üçünü Util/StrongestVFX çizer
	StrongestFinish = 1,
	SpinSlash = 1,
	ThunderCast = 1, -- bu ikisini Util/ThunderclapVFX çizer
	ThunderDash = 1,
	InsectCast = 1, -- bu ikisini Util/InsectPillarVFX çizer
	StingerStab = 1,
	CrowCast = 1, -- bu beşini Util/CrowNinjaVFX çizer
	CrowMoonCast = 1,
	CrowSeal = 1,
	RedMoon = 1,
	PetalBlade = 48,
	BlossomBlade = 40,
	SandTornado = 32,
	DesertStorm = 24,
	DesertDust = 24,
	AquaWave = 16,
	AquaRoll = 16,
	AquaFoam = 32,
	AquaSpray = 32,
	AquaWake = 48,
	TsunamiWave = 8,
	TsunamiRoll = 8,
	TsunamiFoam = 16,
	TsunamiSpray = 16,
	TsunamiWake = 40,
	BloodNova = 24,
	BloodStar = 24,
	BlackFlame = 1,
	DemonFire = 24,
	PoisonMark = 32,
	FireBloom = 32,
	FlameSlash = 1, -- bu üçünü Util/FlamePillarVFX çizer
	FlameDash = 1,
	FlameCharge = 1,
	GodspeedSpark = 1, -- bu dördünü Util/GodspeedVFX çizer
	GodspeedCast = 1,
	GodspeedChain = 1,
	GodspeedRush = 1,
	PirateCharge = 1, -- bu beşini Util/PirateHunterVFX çizer
	PirateDash = 1,
	PirateSpin = 1,
	TripleSlash = 1,
	LoveCast = 1, -- bu üçünü Util/LovePillarVFX çizer
	LoveRush = 1,
	WhipSpin = 1,
	PrinceKick = 1, -- bu beşini Util/PrinceVFX çizer
	PrinceBlaze = 1,
	FireKick = 1,
	BurningStep = 1,
	FoodPlate = 1,
	SwordTornado = 1,
	MagicBeam = 24,
	ShadowAura = 48,
	Bleed = 32,
	FireBurst = 40,
	Lightning = 32,
	LightningRing = 48,
	LightningSparks = 48,
	StormCloud = 24,
	LightningArc = 48,
	LightningContact = 48,
	IceTrail = 48,
	LavaPool = 24,
	LavaBurst = 32,
	BloodSpark = 32,
	LightImpact = 24,
	LightCharge = 24,
	EchoCharge = 24,
	QuincyDraw = 16,
	EchoDraw = 16,
	TwinFlash = 32,
	TwinFlashRed = 32,
	TwinHit = 32,
	TwinHitRed = 32,
	HornetHit = 32,
	SpearBurst = 24,
	SpearBurstGold = 24,
	SpearRing = 40,
	SpearRingGold = 40,
	EnumaWeapon = 4,
	HeavenSpear = 4,
	HeavenChain = 4,
	HeavenTrail = 4,
	ChanceSpear = 4,
	ChanceChain = 4,
	ChanceTrail = 4,
	ChanceGlow = 4,
	LonginusHeld = 4,
	RuptureHeld = 4,
	ShearBladeR = 12,
	ShearBladeL = 12,
	ShearSweepR = 12,
	ShearSweepL = 12,
	ShearArc = 12,
	ShearSnip = 12,
	BloodBladeR = 12,
	BloodBladeL = 12,
	BloodGlowR = 12,
	BloodGlowL = 12,
	BloodSweepR = 12,
	BloodSweepL = 12,
	BloodArc = 12,
	BloodSnip = 12,
	ElishWeapon = 4,
	EnumaMuzzle = 24,
	EnumaHit = 32,
	ElishHit = 32,
	RaikoBlast = 24,
}
-- Yörüngede düz duran değil, oyuncudan dışarı uzanan parçalar (zincirli mızrak). Modelin "Root"u uçta, önü dışarı bakar.
local ORBIT_ARMS: { [string]: boolean } = { HeavenSpear = true, ChanceSpear = true }
local ARM_HEIGHT = 2.5 -- stud; zeminden
local ARM_RADIUS_SPEED = 8 -- 1/sn; mızrağın yarıçapı son kayda bu hızla yaklaşır
-- Aynı anda az uçan iri mermiler: MaxProjectiles kadar kopya gerekmez.
local SHOT_POOL_SIZES: { [string]: number } = {
	GiantArrow = 8,
	SpiralShuriken = 8,
	RedOrb = 8,
	BlueOrb = 8,
	BlueOrbHold = 8,
	SlayerOrbRise = 8,
	SlayerMeteor = 8,
	TwinBullet = 48,
	TwinBulletRed = 48,
	VirtueBullet = 80,
	SinBullet = 80,
	HornetStinger = 48,
	RaikoRocket = 32,
	Longinus = 24,
	DivineRupture = 24,
	LonginusTurn = 12,
	RuptureTurn = 12,
	SunAxe = 8,
	PrideAxe = 8,
	LonginusBack = 24,
	RuptureBack = 24,
	RuptureSlash = 48,
	EnumaThrust = 32,
	ElishThrust = 32,
	ElishBeam = 24,
	ElishTrail = 32,
}
-- Uçmayan, bütün yolunu ömrü boyunca yerde şerit olarak gösteren "mermiler" (ömür = Range / Speed).
local LINE_SHOTS: { [string]: boolean } = { ElishTrail = true }
-- Doğduğu yerde duran "mermiler" (ömür = Range / Speed).
local HOLD_SHOTS: { [string]: boolean } = { BlueOrbHold = true }
-- Havada yükselen ya da düşen mermiler: ömrü boyunca zeminden yüksekliği (stud) From'dan To'ya hızlanarak gider.
local SHOT_HEIGHTS: { [string]: { From: number, To: number } } = {
	SlayerOrbRise = { From = 7, To = 60 },
	SlayerMeteor = { From = 60, To = 1 },
}
-- Dönmeyen, oyuncunun üstünde duran küreler: zeminden yükseklik (stud). Çapı kayıttaki Radius'la büyür, Radius 0 kaldırır.
local ORBIT_BALLS: { [string]: number } = { SlayerOrb = 7 }
local ORBIT_TIMEOUT = 0.6 -- sn; bu kadar yenilenmeyen yörünge kaldırılır
local ORBIT_CORRECTION = 2 -- 1/sn; açı farkı bu hızla kapanır (ağ titremesi yaprakları sıçratmasın)
local ORBIT_TRANSPARENCY = 0.5 -- yer tutucu parçada
local DEFAULT_POOL_SIZE = 40 -- Visuals listesinde olmayan ad için
local FLAT = CFrame.Angles(0, 0, math.pi / 2) -- silindiri yere yatır

local MAX_SHOTS = Config.Swarm.MaxProjectiles

-- Yer efektleri gerçek zemine konur: karakter boyu (kök yüksekliği) değişince disk zeminin altında
-- kalmasın. Havuz parçaları ve mob modelleri CanQuery kapalı; karakterler filtrede.
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.RespectCanCollide = true
groundParams.IgnoreWater = true

local function refreshGroundFilter()
	local list: { Instance } = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(list, player.Character)
		end
	end
	groundParams.FilterDescendantsInstances = list
end

local function effectGroundY(x: number, y: number, z: number): number
	local hit = workspace:Raycast(
		Vector3.new(x, y + GROUND_RAY_UP, z),
		Vector3.new(0, -(GROUND_RAY_UP + GROUND_RAY_DOWN), 0),
		groundParams
	)
	return if hit then hit.Position.Y + GROUND_LIFT else y - ROOT_HEIGHT + GROUND_LIFT
end

local ProjectileRenderer = {
	Name = "ProjectileRenderer",
}

local shotPools: { [number]: Pool } = {} -- görsel numarası -> havuz (0 = varsayılan)
local effectPools: { [number]: Pool } = {}

local shots: { Shot } = {}
local shotCount = 0
local shotById: { [number]: Shot } = {}
local freeShots: { Shot } = {} -- boştaki kayıt tabloları (yeniden kullanılır)
local effects: { Effect } = {}
local effectCount = 0
local freeEffects: { Effect } = {}
local tracked: { [number]: Effect } = {} -- efekt numarası * 256 + Track -> çizilen efekt
local orbits: { [string]: Orbit } = {} -- "<userId>:<efekt>"

-- Efekt adı <-> ağdaki sıra numarası, numara -> hareket.
local effectNumbers: { [string]: number } = {}
local effectMotions: { [number]: EffectMotion.Motion } = {}
for number, name in Config.Visuals.Effects do
	effectNumbers[name] = number
	local motion = EffectMotion.Get(name)
	if motion then
		effectMotions[number] = motion
	end
end

local moveParts: { BasePart } = {}
local moveCFrames: { CFrame } = {}
local lastMoveCount = 0
local parkQueue: { BasePart } = {}
local parkCount = 0
-- Oyuncunun son savuruşu hangi yöndeydi (karakter gidince kayıt da gider).
local sweepBack: { [BasePart]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local arcCount, strikeDelay = 0, 0 -- son yıldırımın zinciri: sunucu çizgileri yıldırımın hemen ardından sırayla yollar
local simTime = 0 -- duraklamada duran görsel saat
local paused = false
local stats = { Spawned = 0, Ended = 0, Effects = 0, Bytes = 0 }

-- Havuzlar (sadece Init) -------------------------------------------------------------------
-- Model yokken vuruş genişliğinden belirgin farklı olan mermilerin yer tutucu boyu (top olarak çizilir).
local PLACEHOLDER_BALLS: { [string]: number } = {
	BossFist = 4, -- Upper Moon yumruğu: çap = 2 x ProjectileRadius (Config)
	RedOrb = 4,
	BlueOrb = 4,
	BlueOrbHold = 4,
	SlayerOrbRise = 5,
	SlayerMeteor = 5,
}
-- Rengi belli olan yer tutucular; diğerlerinin rengi adından üretilir.
local PLACEHOLDER_COLORS: { [string]: Color3 } = {
	RedOrb = Color3.fromRGB(255, 50, 50),
	BlueOrb = Color3.fromRGB(50, 120, 255),
	BlueOrbHold = Color3.fromRGB(50, 120, 255),
	SlayerOrb = Color3.fromRGB(150, 0, 15),
	SlayerOrbRise = Color3.fromRGB(150, 0, 15),
	SlayerMeteor = Color3.fromRGB(150, 0, 15),
	HellBurst = Color3.fromRGB(220, 20, 20),
	Hellfire = Color3.fromRGB(255, 70, 20),
}

local PLACEHOLDER_BLOCKS: { [string]: Vector3 } = {
	GiantArrow = Vector3.new(6, 1, 16), -- genişlik (Config Width), kalınlık, boy
	SpiralShuriken = Vector3.new(10, 1, 10),
	HornetStinger = Vector3.new(0.6, 0.6, 2.6),
	RaikoRocket = Vector3.new(1.2, 1.2, 3.5),
	Longinus = Vector3.new(1.4, 1.4, 11),
	RuptureSlash = Vector3.new(9, 0.5, 2),
	EnumaThrust = Vector3.new(1, 1, 8),
	ElishThrust = Vector3.new(1, 1, 8),
	ElishBeam = Vector3.new(1.6, 1.6, 24),
	ElishTrail = Vector3.new(2.5, 0.15, 24),
}

-- Kendi modeli henüz yoksa başka bir modelin büyütülmüş kopyasıyla çizilen mermiler (Kişi 3 modeli gelince
-- Assets'teki model kullanılır). Crescent modeli ~10 stud genişliğinde.
local SCALED_FALLBACKS: { [string]: { Base: string, Scale: number } } = {
	CrescentGreatSlash = { Base = "Crescent", Scale = 3.8 }, -- 38 stud
	CrescentSlash = { Base = "Crescent", Scale = 1.9 }, -- 19 stud
	CrescentBarrage = { Base = "Crescent", Scale = 1.2 }, -- 12 stud
	BlueOrbHold = { Base = "BlueOrb", Scale = 1 },
	SlayerMeteor = { Base = "SlayerOrbRise", Scale = 1 },
}

local function projectilePlaceholder(name: string): BasePart
	local part = Instance.new("Part")
	part.Name = "Root"
	local ball = PLACEHOLDER_BALLS[name]
	if ball then
		part.Shape = Enum.PartType.Ball
		part.Size = Vector3.new(ball, ball, ball)
	else
		part.Size = PLACEHOLDER_BLOCKS[name] or Vector3.new(0.3, 0.3, 1.8)
	end
	part.Material = Enum.Material.Neon
	part.Color = PLACEHOLDER_COLORS[name] or ModelTemplate.PlaceholderColor(name)
	part.Anchored = true
	ModelTemplate.QuietPart(part)
	return part
end

local function effectPlaceholder(name: string): BasePart
	local part = Instance.new("Part")
	part.Name = "Root"
	part.Shape = if ORBIT_ARMS[name]
		then Enum.PartType.Block
		elseif ORBIT_BALLS[name] then Enum.PartType.Ball
		else Enum.PartType.Cylinder
	part.Size = Vector3.new(0.2, 2, 2)
	part.Material = Enum.Material.Neon
	part.Color = PLACEHOLDER_COLORS[name] or ModelTemplate.PlaceholderColor(name)
	part.Transparency = 0.3
	part.Anchored = true
	ModelTemplate.QuietPart(part)
	return part
end

local function buildPool(
	folder: Folder,
	category: string,
	name: string,
	size: number,
	makePlaceholder: (string) -> BasePart
): Pool
	local model, _, offset = ModelTemplate.FromAssets(category, name, "ProjectileRenderer")
	local fallback = SCALED_FALLBACKS[name]
	if model == nil and fallback and category == "Projectiles" then
		local base, baseRoot = ModelTemplate.FromAssets(category, fallback.Base, "ProjectileRenderer")
		if base and base:IsA("Model") and baseRoot then
			base:ScaleTo(base:GetScale() * fallback.Scale)
			model, offset = base, base:GetPivot():ToObjectSpace(baseRoot.CFrame)
		end
	end
	local template: Instance = model or makePlaceholder(name)
	local templateRoot = if template:IsA("BasePart") then template else (template :: any).Root :: BasePart
	local radius = if model then model:GetAttribute("Radius") else nil
	local lift = if model then model:GetAttribute("Lift") else nil
	local pool: Pool = {
		Free = {},
		FreeCount = 0,
		Offset = offset,
		Placeholder = model == nil,
		Size = templateRoot.Size,
		Color = templateRoot.Color,
		All = table.create(size),
		Glow = if model and templateRoot.Material == Enum.Material.Neon then templateRoot.Color else nil,
		Radius = if type(radius) == "number" and radius > 0 then radius else nil,
		Lift = if type(lift) == "number" then lift else 0,
	}
	local sub = Instance.new("Folder")
	sub.Name = `{category}_{name}`
	for i = 1, size do
		local copy, root = ModelTemplate.CloneWithRoot(template)
		copy.Name = `{name}_{i}`
		if copy:IsA("Model") then
			copy:PivotTo(PARK)
		else
			root.CFrame = PARK
		end
		copy.Parent = sub
		pool.FreeCount += 1
		pool.Free[pool.FreeCount] = root
		pool.All[i] = root
	end
	sub.Parent = folder
	return pool
end

local function take(pool: Pool): BasePart?
	if pool.FreeCount == 0 then
		return nil
	end
	local root = pool.Free[pool.FreeCount]
	pool.Free[pool.FreeCount] = nil
	pool.FreeCount -= 1
	return root
end

local function giveBack(pool: Pool, root: BasePart)
	pool.FreeCount += 1
	pool.Free[pool.FreeCount] = root
	parkCount += 1
	parkQueue[parkCount] = root
end

local function updateGlow()
	local share = math.clamp((GLOW_EXPOSURE - Lighting.ExposureCompensation) / GLOW_EXPOSURE, 0, 1)
	local boost = GLOW_BOOST ^ share
	for _, pools in { shotPools, effectPools } do
		for _, pool in pools do
			local glow = pool.Glow
			if glow then
				pool.Color =
					Color3.new(math.min(glow.R * boost, 1), math.min(glow.G * boost, 1), math.min(glow.B * boost, 1))
				for _, root in pool.All do
					root.Color = pool.Color
				end
			end
		end
	end
end

-- Mermiler ---------------------------------------------------------------------------------
local function releaseShot(shot: Shot)
	local last = shots[shotCount]
	shots[shot.Index] = last
	last.Index = shot.Index
	shots[shotCount] = nil
	shotCount -= 1
	if shotById[shot.Id] == shot then
		shotById[shot.Id] = nil
	end
	giveBack(shot.Pool, shot.Root)
	table.insert(freeShots, shot)
end

-- Modeli ölçekler ve efekt noktasından Root'a ofseti döner. Boy sadece değişince yazılır.
local function fitModel(pool: Pool, root: BasePart, rotation: CFrame, scale: Vector3): CFrame
	local size = pool.Size * scale
	if root.Size ~= size then
		root.Size = size
	end
	local offset = pool.Offset
	return CFrame.new(0, pool.Lift, 0) * rotation * CFrame.new(offset.Position * scale) * offset.Rotation
end

local function radiusScale(pool: Pool, radius: number): Vector3
	local base = pool.Radius
	return if base and radius > 0 then Vector3.one * (radius / base) else Vector3.one
end

-- Aynı yerde duran, yenilenen sabit efekt (lav birikintisi, buz izi, alev çizgisi).
local function heldEffect(pool: Pool, position: Vector3): Effect?
	for k = 1, effectCount do
		local e = effects[k]
		if e.Pool == pool and not e.Moving and (e.Position - position).Magnitude < HOLD_DISTANCE then
			return e
		end
	end
	return nil
end

local function spawnEffect(
	effect: number,
	x: number,
	y: number,
	z: number,
	radius: number,
	anchor: BasePart?,
	offsetX: number,
	offsetZ: number,
	yaw: number,
	scale: Vector3?,
	velocity: Vector3?,
	duration: number?,
	track: number?,
	delay: number? -- sn; efekt bu kadar sonra görünür
): Effect?
	stats.Effects += 1
	local pool = effectPools[effect] or effectPools[0]
	local key = if track and track > 0 then effect * 256 + track else 0
	local current = if key > 0 then tracked[key] else nil
	if current and velocity then
		-- Aynı hortum / bulut: parça yerinde kalır, yeni yolu yazılır.
		local net = Vector3.new(x, effectGroundY(x, y, z), z)
		current.Error = current.Position - net
		current.Net, current.Velocity = net, velocity
		current.Start, current.Duration = simTime, duration or EFFECT_DURATION
		current.Radius = radius
		if not pool.Placeholder then
			current.Rotation = CFrame.Angles(0, yaw, 0)
			current.Scale = radiusScale(pool, radius)
			current.Local = fitModel(pool, current.Root, current.Rotation, current.Scale)
		end
		return current
	end
	local position = Vector3.new(x, effectGroundY(x, y, z), z)
	local motion = if pool.Placeholder then nil else effectMotions[effect]
	if motion then
		if motion.Hold and velocity == nil and anchor == nil then
			local held = heldEffect(pool, position)
			if held then
				held.Start, held.Scale = math.max(simTime, held.Born), scale or radiusScale(pool, radius)
				return held
			end
		end
		if motion.Ends then
			local ended = heldEffect(effectPools[effectNumbers[motion.Ends]], position)
			if ended then
				ended.Duration = 0
			end
		end
		if motion.Scatter then
			yaw = (x * 7.3 + z * 3.1) % (2 * math.pi)
		end
		duration = duration or EffectMotion.Life(motion)
	end
	local root = take(pool)
	if root == nil then
		return nil
	end
	local e = table.remove(freeEffects)
	if e == nil then
		e = {
			Index = 0,
			Root = root,
			Pool = pool,
			Position = Vector3.zero,
			Radius = 0,
			Start = 0,
			Anchor = nil,
			OffsetX = 0,
			OffsetZ = 0,
			Rotation = CFrame.identity,
			Local = CFrame.identity,
			Duration = EFFECT_DURATION,
			Moving = false,
			Key = 0,
			Net = Vector3.zero,
			Velocity = Vector3.zero,
			Error = Vector3.zero,
			Motion = nil,
			Born = 0,
			Scale = Vector3.one,
			Long = false,
			Flash = -1,
			Layers = nil,
			Trail = nil,
			TrailAt = 0,
		}
	end
	effectCount += 1
	local rec = e :: Effect
	rec.Index, rec.Root, rec.Pool = effectCount, root, pool
	rec.Position = position
	rec.Motion, rec.Born, rec.Long = motion, simTime + (delay or 0), scale ~= nil
	rec.Radius, rec.Start, rec.Flash = radius, rec.Born, -1
	rec.Anchor, rec.OffsetX, rec.OffsetZ = anchor, offsetX, offsetZ
	rec.Duration, rec.Key, rec.Moving = duration or EFFECT_DURATION, key, velocity ~= nil
	rec.Net, rec.Velocity, rec.Error = rec.Position, velocity or Vector3.zero, Vector3.zero
	if pool.Placeholder then
		rec.Rotation = FLAT
		rec.Local = FLAT * pool.Offset
	else
		if BILLBOARD_EFFECTS[Config.Visuals.Effects[effect]] then
			local camera = workspace.CurrentCamera
			yaw = ProjectileProtocol.Yaw(if camera then camera.CFrame.LookVector else nil)
		end
		rec.Rotation = CFrame.Angles(0, yaw, 0)
		if motion and motion.Sweep and anchor then
			local back = not sweepBack[anchor]
			sweepBack[anchor] = back
			if not back then
				rec.Rotation *= CFrame.Angles(0, 0, math.pi) -- ters yüz: aynı model öbür yöne savrulur
			end
		end
		rec.Scale = scale or radiusScale(pool, radius)
		rec.Local = fitModel(pool, root, rec.Rotation, rec.Scale)
	end
	local name = Config.Visuals.Effects[effect]
	rec.Layers = if pool.Placeholder then nil else EffectLayers.Take(name)
	rec.Trail, rec.TrailAt = EffectLayers.Trail(name), 0
	if key > 0 then
		tracked[key] = rec
	end
	effects[effectCount] = rec
	return rec
end

-- İstemcinin eklediği efekt: modeli yoksa çizilmez. height verilirse zemin yerine o yükseklikte durur.
local function spawnLocal(
	name: string,
	x: number,
	y: number,
	z: number,
	yaw: number,
	height: number?,
	radius: number?,
	delay: number?
): Effect?
	local number = effectNumbers[name]
	local pool = if number then effectPools[number] else nil
	if pool == nil or pool.Placeholder then
		return nil
	end
	local rec = spawnEffect(number, x, y, z, radius or 0, nil, 0, 0, yaw, nil, nil, nil, nil, delay)
	if rec and height then
		rec.Position = Vector3.new(x, height - pool.Lift, z)
	end
	return rec
end

-- Yıldırımın çarptığı yer: yerde açılan halka ve sıçrayan parçalar.
local function spawnGroundHit(x: number, y: number, z: number, yaw: number, radius: number, delay: number)
	spawnLocal("LightningRing", x, y, z, yaw, nil, radius, delay)
	spawnLocal("LightningSparks", x, y, z, yaw, nil, radius * SPARK_SHARE, delay)
end

-- Yıldırımın tepesini from noktasına getirir (dibi yerinde kalır).
local function aimBolt(bolt: Effect?, from: Vector3)
	if bolt == nil or bolt.Pool.Placeholder then
		return
	end
	local up = from - bolt.Position
	local flat = math.sqrt(up.X * up.X + up.Z * up.Z)
	if flat > 1e-3 then
		local axis = Vector3.new(up.Z / flat, 0, -up.X / flat)
		bolt.Rotation = CFrame.fromAxisAngle(axis, math.atan2(flat, up.Y)) * bolt.Rotation
	end
	bolt.Scale = Vector3.new(bolt.Scale.X, up.Magnitude / bolt.Pool.Size.Y, bolt.Scale.Z)
end

-- Thunderbolt / Storm Cloud yıldırımı: üstündeki bulut parlar, yıldırım iner, ince bir ikinci çakma gelir.
local function spawnStrike(effect: number, x: number, y: number, z: number, radius: number)
	arcCount, strikeDelay = 0, 0
	local clouds = effectPools[effectNumbers.StormCloud]
	local cloud: Effect? = nil
	local best = CLOUD_RANGE
	for k = 1, effectCount do
		local e = effects[k]
		if e.Pool == clouds and not clouds.Placeholder then
			local distance = math.sqrt((e.Position.X - x) ^ 2 + (e.Position.Z - z) ^ 2)
			if distance < best then
				cloud, best = e, distance
			end
		end
	end
	if cloud then
		cloud.Flash = simTime
		strikeDelay = CLOUD_LEAD
	end
	local yaw = (x * 7.3 + z * 3.1) % (2 * math.pi)
	local bolt = spawnEffect(effect, x, y, z, radius, nil, 0, 0, yaw, nil, nil, nil, nil, strikeDelay)
	if effectPools[effect].Placeholder then
		return
	end
	local after = spawnLocal("Lightning", x + 0.5, y, z + 0.3, yaw + 3.3, nil, nil, strikeDelay + AFTER_DELAY)
	local motion = EffectMotion.Get("LightningAfter")
	if after and motion then
		after.Motion, after.Duration = motion, EffectMotion.Life(motion)
	end
	if cloud then
		-- Bulut hedefin tam üstünde olmayabilir: yıldırım buluttan hedefe eğik iner.
		local from = cloud.Position + Vector3.new(0, clouds.Lift, 0)
		aimBolt(bolt, from)
		aimBolt(after, from)
	end
	spawnGroundHit(x, y, z, yaw, radius, strikeDelay + STRIKE_FALL)
end

-- Çizgi efekti: model çizginin boyuna uzatılır (genişlik ve yükseklik yarım genişlikle büyür); model yoksa
-- çizgi boyunca yer tutucu diskler.
local function spawnLine(
	effect: number,
	x: number,
	y: number,
	z: number,
	dirX: number,
	dirZ: number,
	halfWidth: number,
	length: number
)
	if Config.Visuals.Effects[effect] == "GodspeedChain" then
		GodspeedVFX.Chain(simTime, Vector3.new(x, effectGroundY(x, y, z), z), Vector3.new(dirX, 0, dirZ), length)
		return
	end
	local pool = effectPools[effect] or effectPools[0]
	if pool.Placeholder then
		local segments = math.max(math.ceil(length / LINE_DISC_SPACING), 1)
		local step = length / segments
		local radius = math.max(halfWidth, step / 2)
		for k = 0, segments - 1 do
			local along = (k + 0.5) * step
			spawnEffect(effect, x + dirX * along, y, z + dirZ * along, radius, nil, 0, 0, 0)
		end
		return
	end
	local wide = halfWidth / (pool.Radius or halfWidth)
	local yaw = ProjectileProtocol.Yaw(Vector3.new(dirX, 0, dirZ))
	local piece = LINE_PIECES[Config.Visuals.Effects[effect]]
	if piece then
		local count = math.max(math.round(length / piece), 1)
		local size = Vector3.new(wide, wide, length / count)
		for k = 1, count do
			local share = (k - 0.5) / count
			local along = share * length
			-- Komşu parçalar ters döner: aynı alevler yan yana tekrar etmesin.
			local turn = if k % 2 == 0 then yaw else yaw + math.pi
			local px, pz = x + dirX * along, z + dirZ * along
			local delay = share * LINE_WAVE_TIME
			spawnEffect(effect, px, y, pz, halfWidth, nil, 0, 0, turn, size, nil, nil, nil, delay)
		end
		return
	end
	local delay: number? = LINE_DELAYS[Config.Visuals.Effects[effect]]
	if effect == effectNumbers.LightningArc then
		delay = strikeDelay + STRIKE_FALL + CHAIN_TIME * (1 - CHAIN_RATIO ^ arcCount)
		arcCount += 1
		local tipX, tipZ = x + dirX * length, z + dirZ * length
		spawnLocal("LightningContact", tipX, y, tipZ, yaw, nil, nil, delay + ARC_GROW)
		spawnGroundHit(tipX, y, tipZ, yaw, ARC_RING, delay + ARC_GROW)
	end
	local middle = length / 2
	spawnEffect(
		effect,
		x + dirX * middle,
		y,
		z + dirZ * middle,
		halfWidth,
		nil,
		0,
		0,
		yaw,
		Vector3.new(wide, wide, length),
		nil,
		nil,
		nil,
		delay
	)
end

local function rootOf(userId: number): BasePart?
	local owner = Players:GetPlayerByUserId(userId)
	local character = owner and owner.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function releaseOrbit(key: string, orbit: Orbit)
	for _, root in orbit.Roots do
		if orbit.Pool.Placeholder then
			root.Transparency = 0.3
		end
		giveBack(orbit.Pool, root)
	end
	ChainSpear.Release(orbit.Extras)
	orbits[key] = nil
end

local function updateOrbit(
	effect: number,
	userId: number,
	radius: number,
	angle: number,
	spin: number,
	count: number,
	orbitRadius: number,
	secondCount: number,
	secondOrbitRadius: number
)
	stats.Effects += 1
	local root = rootOf(userId)
	if root == nil then
		return
	end
	local key = `{userId}:{effect}`
	local orbit = orbits[key]
	local pool = effectPools[effect] or effectPools[0]
	local total = count + secondCount
	local tide = if pool.Placeholder then nil else ORBIT_TIDES[Config.Visuals.Effects[effect]]
	if tide then
		total = math.clamp(TIDE_BASE_LAYERS + total - TIDE_BASE_COUNT, TIDE_BASE_LAYERS, #tide)
	end
	-- Yaprak sayısı ya da karakter değişince (seviye, evrim, dirilme) halka yeniden kurulur.
	if orbit and (orbit.Count ~= count or #orbit.Roots ~= total or orbit.Anchor ~= root) then
		releaseOrbit(key, orbit)
		orbit = nil :: any
	end
	if ORBIT_BALLS[Config.Visuals.Effects[effect]] and radius <= 0 then
		if orbit then
			releaseOrbit(key, orbit)
		end
		return
	end
	local p = root.Position
	if orbit == nil then
		if pool.FreeCount < total then
			return -- eksik yapraklı halka çizilmez; yer açılınca sonraki kayıtta kurulur
		end
		local roots: { BasePart } = table.create(total)
		for _ = 1, total do
			local part = take(pool) :: BasePart
			if pool.Placeholder then
				part.Transparency = ORBIT_TRANSPARENCY
			end
			table.insert(roots, part)
		end
		orbit = {
			Roots = roots,
			Pool = pool,
			Anchor = root,
			Y = 0,
			Radius = -1,
			Angle = angle,
			Error = 0,
			Spin = spin,
			Count = count,
			OrbitRadius = orbitRadius,
			OrbitTarget = orbitRadius,
			SecondOrbitRadius = secondOrbitRadius,
			Seen = simTime,
			Local = pool.Offset,
			Arm = ORBIT_ARMS[Config.Visuals.Effects[effect]] == true,
			Extras = if pool.Placeholder then {} else ChainSpear.Take(Config.Visuals.Effects[effect]),
			Tide = tide,
			Turned = 0,
			Ball = ORBIT_BALLS[Config.Visuals.Effects[effect]],
		}
		orbits[key] = orbit
	end
	if orbit.Radius ~= radius then
		orbit.Radius = radius
		if orbit.Pool.Placeholder and not orbit.Arm then
			for _, part in orbit.Roots do
				part.Size = Vector3.new(if orbit.Ball then radius * 2 else 0.2, radius * 2, radius * 2)
			end
		elseif not orbit.Pool.Placeholder and not orbit.Arm and not orbit.Ball and not orbit.Tide then
			local scale = radiusScale(orbit.Pool, radius)
			for _, part in orbit.Roots do
				orbit.Local = fitModel(orbit.Pool, part, CFrame.identity, scale)
			end
		end
	end
	orbit.Y = effectGroundY(p.X, p.Y, p.Z)
	orbit.Error = (angle - orbit.Angle + math.pi) % (2 * math.pi) - math.pi
	orbit.Spin, orbit.OrbitTarget, orbit.SecondOrbitRadius = spin, orbitRadius, secondOrbitRadius
	if not orbit.Arm then
		orbit.OrbitRadius = orbitRadius
	end
	orbit.Seen = simTime
end

local CANNON_BALL = table.find(Config.Visuals.Projectiles, "CannonBall")

local handlers: ProjectileProtocol.Handlers = {
	Spawn = function(id, visual, x, y, z, dirX, dirZ, speed, range)
		stats.Spawned += 1
		if visual == CANNON_BALL then
			MobRenderer:OnEnemyShot(x, z) -- topu atan mobun Attack animasyonu
		end
		local pool = shotPools[visual] or shotPools[0]
		local root = take(pool)
		if root == nil then
			return -- havuz dolu: bu mermi çizilmez
		end
		local previous = shotById[id]
		if previous then
			releaseShot(previous)
		end
		local shot = table.remove(freeShots)
		if shot == nil then
			shot = {
				Id = 0,
				Index = 0,
				Root = root,
				Pool = pool,
				X = 0,
				Y = 0,
				Z = 0,
				DirX = 1,
				DirZ = 0,
				Speed = 0,
				Range = 0,
				Start = 0,
				Rotation = CFrame.identity,
				Heights = nil,
				Hold = false,
				Line = false,
				Spin = 0,
				Roll = 0,
				Ring = nil,
				RingAt = 0,
				Ends = nil,
				Beam = false,
				Flip = false,
				Throw = false,
				Side = nil,
			}
		end
		local s = shot :: Shot
		shotCount += 1
		s.Id, s.Index, s.Root, s.Pool = id, shotCount, root, pool
		s.X, s.Y, s.Z, s.DirX, s.DirZ = x, y, z, dirX, dirZ
		s.Speed, s.Range, s.Start = speed, range, simTime
		s.Rotation = CFrame.lookAlong(Vector3.zero, Vector3.new(dirX, 0, dirZ)) * pool.Offset
		local visualName = Config.Visuals.Projectiles[visual]
		s.Hold, s.Line = HOLD_SHOTS[visualName] == true, LINE_SHOTS[visualName] == true
		s.Heights = SHOT_HEIGHTS[visualName]
		s.Spin = SHOT_SPINS[visualName] or 0
		s.Roll = SHOT_ROLLS[visualName] or 0
		s.Ring, s.RingAt = SHOT_RINGS[visualName], RING_SPACING
		s.Flip = SHOT_FLIPS[visualName] ~= nil
		s.Throw = SHOT_THROWS[visualName] == true
		s.Ends, s.Beam = SHOT_ENDS[visualName], BEAM_SHOTS[visualName] == true and not pool.Placeholder
		if s.Line or s.Heights then
			s.Y = effectGroundY(x, y, z)
		end
		if s.Line then
			root.Size = Vector3.new(root.Size.X, root.Size.Y, range)
		end
		shots[shotCount] = s
		shotById[id] = s
		local flash = SHOT_FLASHES[visualName]
		local muzzle = ArrowCharge.Muzzle(simTime, visualName, x, z) or HeldSpear.Muzzle(simTime, visualName, x, z)
		s.Side = if muzzle then muzzle - Vector3.new(x, y, z) else nil
		local gun = SHOT_MUZZLES[visualName]
		if gun and not pool.Placeholder then
			local yaw = ProjectileProtocol.Yaw(Vector3.new(dirX, 0, dirZ))
			local turn = CFrame.Angles(0, yaw, 0)
			local at = turn * gun.At
			s.Side = turn * gun.From
			spawnLocal(gun.Flash, x + at.X, y + at.Y, z + at.Z, yaw, y + at.Y, nil, gun.Delay)
		elseif flash and muzzle then
			spawnLocal(
				flash,
				muzzle.X,
				muzzle.Y,
				muzzle.Z,
				ProjectileProtocol.Yaw(Vector3.new(dirX, 0, dirZ)),
				muzzle.Y
			)
		elseif flash then
			local yaw = ProjectileProtocol.Yaw(Vector3.new(dirX, 0, dirZ))
			spawnLocal(flash, x + dirX * FLASH_FORWARD, y, z + dirZ * FLASH_FORWARD, yaw, y)
		end
	end,
	End = function(id)
		local shot = shotById[id]
		if shot then
			stats.Ended += 1
			releaseShot(shot)
		end
	end,
	Effect = function(effect, x, y, z, radius, yaw)
		if effect == effectNumbers.Lightning and radius > STRIKE_RADIUS then
			spawnStrike(effect, x, y, z, radius)
			return
		end
		if BlastGodVFX.IsBlast(Config.Visuals.Effects[effect]) then
			BlastGodVFX.Blast(simTime, Vector3.new(x, effectGroundY(x, y, z), z), radius)
			return
		end
		local visual = Config.Visuals.Effects[effect]
		if HalfColdVFX.IsField(visual, radius) then
			HalfColdVFX.Field(simTime, visual, Vector3.new(x, effectGroundY(x, y, z), z), radius, yaw)
			return
		end
		if visual == "SpinSlash" or visual == "StrongestFinish" then
			local ground = Vector3.new(x, effectGroundY(x, y, z), z)
			StrongestVFX.Slash(simTime, ground, radius, yaw, visual == "StrongestFinish")
			return
		end
		if visual == "BlackFlame" then
			CrowNinjaVFX.Flame(simTime, Vector3.new(x, effectGroundY(x, y, z), z), radius)
			return
		end
		if visual == "FlameDash" then
			return -- izi FlameSlash başlatır, süresince Util/FlamePillarVFX çizer
		end
		if visual == "GodspeedSpark" then
			GodspeedVFX.Spark(simTime, Vector3.new(x, effectGroundY(x, y, z), z), radius)
			return
		end
		if visual == "TripleSlash" then
			PirateHunterVFX.Cut(simTime, Vector3.new(x, effectGroundY(x, y, z), z), radius)
			return
		end
		if visual == "SwordTornado" then
			PirateHunterVFX.Tornado(simTime, Vector3.new(x, effectGroundY(x, y, z), z), radius)
			return
		end
		if visual == "FireKick" then
			PrinceVFX.Impact(simTime, Vector3.new(x, effectGroundY(x, y, z), z), radius)
			return
		end
		if visual == "BurningStep" then
			PrinceVFX.Step(simTime, Vector3.new(x, effectGroundY(x, y, z), z), radius)
			return
		end
		if visual == "FoodPlate" then
			PrinceVFX.Plate(simTime, Vector3.new(x, effectGroundY(x, y, z), z), radius)
			return
		end
		if visual == "CrowSeal" then
			CrowNinjaVFX.Seal(simTime, Vector3.new(x, effectGroundY(x, y, z), z), radius)
			return
		end
		if visual == "RedMoon" then
			CrowNinjaVFX.Moon(simTime, Vector3.new(x, effectGroundY(x, y, z), z), radius)
			return
		end
		if visual == "StingerStab" then
			InsectPillarVFX.Stab(simTime, Vector3.new(x, effectGroundY(x, y, z), z), radius)
			return
		end
		if effect == effectNumbers.HandBloom then
			local ground = Vector3.new(x, effectGroundY(x, y, z), z)
			DevilChildVFX.Bloom(simTime, ground, radius)
			return
		end
		if effect == effectNumbers.CrimsonExplosion then
			ArchwizardVFX.Explode(simTime, Vector3.new(x, effectGroundY(x, y, z), z), radius)
			return
		end
		spawnEffect(effect, x, y, z, radius, nil, 0, 0, yaw)
	end,
	Moving = function(effect, x, y, z, radius, yaw, velX, velZ, duration, track)
		local velocity = Vector3.new(velX, 0, velZ)
		spawnEffect(effect, x, y, z, radius, nil, 0, 0, yaw, nil, velocity, duration, track)
	end,
	Line = spawnLine,
	AttachedEffect = function(effect, userId, dx, dy, dz, radius, yaw)
		-- Sahibinin karakteri bu istemcide yoksa (yüklenmedi, çıktı) efekt bağsız çizilemez; atlanır.
		local root = rootOf(userId)
		if root == nil then
			return
		end
		local name = Config.Visuals.Effects[effect]
		if name == "BlastGodLeap" then
			local at = root.Position
			BlastGodVFX.Leap(simTime, userId, root, effectGroundY(at.X, at.Y, at.Z))
			return
		end
		if name == "DevilChildCast" then
			DevilChildVFX.Cast(simTime, userId, root)
			return
		end
		if name == "HalfColdCast" then
			HalfColdVFX.Cast(simTime, userId, root)
			return
		end
		if name == "StrongestCast" then
			StrongestVFX.Cast(simTime, userId, root, yaw, radius)
			return
		end
		if name == "CrowCast" or name == "CrowMoonCast" then
			CrowNinjaVFX.Cast(simTime, userId, root, yaw, radius, name == "CrowMoonCast")
			return
		end
		if name == "FlameSlash" then
			local at = root.Position
			FlamePillarVFX.Slash(simTime, userId, root, yaw, radius, effectGroundY(at.X, at.Y, at.Z))
			return
		end
		if name == "FlameCharge" then
			FlamePillarVFX.Breath(simTime, userId, root, radius)
			return
		end
		if name == "GodspeedCast" then
			GodspeedVFX.Cast(simTime, userId, root, yaw, radius)
			return
		end
		if name == "GodspeedRush" then
			GodspeedVFX.Rush(simTime, userId, root)
			return
		end
		if name == "PirateCharge" then
			PirateHunterVFX.Charge(simTime, userId, root, yaw)
			return
		end
		if name == "PirateDash" then
			local at = root.Position
			PirateHunterVFX.Dash(simTime, userId, root, yaw, radius, effectGroundY(at.X, at.Y, at.Z))
			return
		end
		if name == "PirateSpin" then
			PirateHunterVFX.Spin(simTime, userId, root, yaw, radius)
			return
		end
		if name == "LoveCast" then
			LovePillarVFX.Dance(simTime, userId, root, yaw)
			return
		end
		if name == "LoveRush" then
			LovePillarVFX.Rush(simTime, userId, root, yaw)
			return
		end
		if name == "WhipSpin" then
			LovePillarVFX.Whip(simTime, userId, root, radius)
			return
		end
		if name == "PrinceKick" then
			PrinceVFX.Kick(simTime, userId, root, yaw, radius)
			return
		end
		if name == "PrinceBlaze" then
			PrinceVFX.Blaze(simTime, userId, root, yaw)
			return
		end
		if name == "InsectCast" then
			InsectPillarVFX.Cast(simTime, userId, root, yaw, radius)
			return
		end
		if name == "ThunderCast" then
			ThunderclapVFX.Cast(simTime, userId, root, math.round(radius))
			return
		end
		if name == "ThunderDash" then
			ThunderclapVFX.Dash(simTime, userId, root, yaw, radius)
			return
		end
		if name == "ChantCircle" then
			local at = root.Position
			ArchwizardVFX.Chant(simTime, userId, root, effectGroundY(at.X, at.Y, at.Z))
			return
		end
		if name and ArrowCharge.Handles(name) then
			ArrowCharge.Update(simTime, name, userId, root, yaw, math.round(radius))
			return
		end
		if name and RecoilWeapon.Handles(name) then
			RecoilWeapon.Update(simTime, name, userId, root, yaw)
			return
		end
		if name and HeldSpear.Handles(name) then
			HeldSpear.Update(simTime, name, userId, root, yaw, math.round(radius))
			return
		end
		if name and ShearCut.Handles(name) then
			ShearCut.Start(simTime, name, root, yaw, radius * 2) -- kayıttaki yarıçap yarım dairenin yarısıdır
			return
		end
		local p = root.Position
		spawnEffect(effect, p.X + dx, p.Y + dy, p.Z + dz, radius, root, dx, dz, yaw)
	end,
	Orbit = updateOrbit,
	Telegraph = function(shape, x, y, z, dirX, dirZ, length, width, duration)
		TelegraphRenderer.Spawn(simTime, shape, x, y, z, dirX, dirZ, length, width, duration)
	end,
	Sound = function(sound, userId)
		local name = ProjectileProtocol.SoundName(sound)
		if name then
			Sfx.PlayCombat(name, userId == Players.LocalPlayer.UserId)
		end
	end,
}

local function releaseEffect(e: Effect)
	local last = effects[effectCount]
	effects[e.Index] = last
	last.Index = e.Index
	effects[effectCount] = nil
	effectCount -= 1
	if e.Pool.Placeholder then
		e.Root.Transparency = 0.3
	end
	if e.Motion and e.Motion.Fade then
		e.Root.Transparency = 0
	end
	if e.Flash >= 0 then
		e.Root.Color = e.Pool.Color
	end
	if e.Key > 0 then
		tracked[e.Key] = nil
		e.Key = 0
	end
	if e.Layers then
		EffectLayers.Release(e.Layers)
		e.Layers = nil
	end
	e.Anchor = nil
	giveBack(e.Pool, e.Root)
	table.insert(freeEffects, e)
end

-- Kare döngüsü --------------------------------------------------------------------------
-- Yerdeki çizginin (LINE_SHOTS) boyu; yaşı ve kalan ömrüne göre.
local function lineScale(age: number, left: number): Vector3
	local wide, tall = 1, 1
	for k = 2, #LINE_OPEN do
		local a, b = LINE_OPEN[k - 1], LINE_OPEN[k]
		if age <= b[1] then
			local t = (age - a[1]) / (b[1] - a[1])
			wide, tall = a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t
			break
		end
	end
	local close = math.clamp(left / LINE_CLOSE, 0.05, 1)
	local flicker = 1 + 0.16 * math.sin(age * 23) + 0.09 * math.sin(age * 37 + 1)
	return Vector3.new(wide * close, tall * close * flicker, 1)
end

-- Işının kalınlığı; bittiyse nil.
local function beamWidth(age: number): number?
	for k = 2, #BEAM_WIDTHS do
		local a, b = BEAM_WIDTHS[k - 1], BEAM_WIDTHS[k]
		if age <= b[1] then
			return a[2] + (b[2] - a[2]) * (age - a[1]) / (b[1] - a[1])
		end
	end
	return nil
end

local function render(frameDt: number)
	-- Seviye atlama duraklamasında sunucu mermileri de durur; görsel saat de durur.
	if not paused then
		simTime += frameDt
	end
	local now = simTime
	local n = 0

	local i = shotCount
	while i >= 1 do
		local shot = shots[i]
		i -= 1
		local distance = shot.Speed * (now - shot.Start)
		if shot.Beam then
			local age = now - shot.Start
			local width = beamWidth(age)
			if width then
				local from = Vector3.new(shot.X, shot.Y, shot.Z) + (shot.Side or Vector3.zero)
				local reach = math.min(BEAM_START + distance, BEAM_LENGTH, shot.Range)
				local to = Vector3.new(shot.X + shot.DirX * BEAM_LENGTH, shot.Y, shot.Z + shot.DirZ * BEAM_LENGTH)
				local scale = Vector3.new(width, width, reach / shot.Pool.Size.Z)
				n += 1
				moveParts[n] = shot.Root
				moveCFrames[n] = CFrame.lookAt(from, to)
					* CFrame.new(0, 0, -reach / 2)
					* fitModel(shot.Pool, shot.Root, CFrame.identity, scale)
			else
				releaseShot(shot)
			end
		elseif distance >= shot.Range then
			local ends = shot.Ends
			if ends then
				local x, z = shot.X + shot.DirX * shot.Range, shot.Z + shot.DirZ * shot.Range
				spawnLocal(ends, x, shot.Y, z, ProjectileProtocol.Yaw(Vector3.new(shot.DirX, 0, shot.DirZ)), shot.Y)
			end
			releaseShot(shot)
		else
			if shot.Line then
				distance = shot.Range / 2
			elseif shot.Hold then
				distance = 0
			end
			local height = shot.Y
			local heights = shot.Heights
			if heights then
				height += heights.From + (heights.To - heights.From) * (distance / shot.Range) ^ 2
			end
			n += 1
			moveParts[n] = shot.Root
			local ring = shot.Ring
			if ring and distance >= shot.RingAt then
				local at = shot.RingAt
				shot.RingAt += RING_SPACING
				local yaw = ProjectileProtocol.Yaw(Vector3.new(shot.DirX, 0, shot.DirZ))
				spawnLocal(ring, shot.X + shot.DirX * at, shot.Y, shot.Z + shot.DirZ * at, yaw, shot.Y)
			end
			local rotation = shot.Rotation
			if shot.Spin ~= 0 then
				rotation = CFrame.Angles(0, shot.Spin * now, 0) * rotation -- ortak saat: parça parça gelen dönüşte sıçramaz
			elseif shot.Roll ~= 0 then
				local axis = Vector3.new(shot.DirX, 0, shot.DirZ)
				rotation = CFrame.fromAxisAngle(axis, shot.Roll * (now - shot.Start)) * rotation
			end
			if shot.Flip then
				local age = now - shot.Start
				local share = math.clamp(age / FLIP_TIME, 0, 1)
				local turn = math.pi * (1 - share * share * (3 - 2 * share))
				local facing = CFrame.lookAlong(Vector3.zero, Vector3.new(shot.DirX, 0, shot.DirZ))
				rotation = facing * CFrame.Angles(turn, 0, 0) * shot.Pool.Offset
				height += FLIP_HEIGHT * math.sin(math.pi * math.min(age / 0.2, 1))
			end
			moveCFrames[n] = rotation
				+ Vector3.new(shot.X + shot.DirX * distance, height, shot.Z + shot.DirZ * distance)
			if shot.Line and not shot.Pool.Placeholder then
				local age = now - shot.Start
				local scale = lineScale(age, shot.Range / shot.Speed - age)
					* Vector3.new(1, 1, shot.Range / shot.Pool.Size.Z)
				local facing = CFrame.lookAlong(Vector3.zero, Vector3.new(shot.DirX, 0, shot.DirZ))
				moveCFrames[n] = facing * fitModel(shot.Pool, shot.Root, CFrame.identity, scale)
					+ moveCFrames[n].Position
			end
			if shot.Throw then
				local share = distance / shot.Range
				local facing =
					CFrame.lookAlong(Vector3.new(shot.X, shot.Y, shot.Z), Vector3.new(shot.DirX, 0, shot.DirZ))
				local size, tilt, at = 1, 0, THROW_SIDE
				if share < THROW_WINDUP then
					local ready = share / THROW_WINDUP
					size = 0.2 + 0.8 * math.min(ready * 2, 1)
					tilt = 1.1 * ready * ready
					at *= Vector3.new(1, 0.4 + 0.6 * ready, 0)
					at += Vector3.new(0, 0, 0.9 * ready)
				else
					local fly = (share - THROW_WINDUP) / (1 - THROW_WINDUP)
					size = math.min(1, (1 - fly) * 12 + 0.1)
					tilt = 1.1 - THROW_TURNS * 2 * math.pi * fly
					at = at * (1 - fly)
						+ Vector3.new(0, 1.2 * math.sin(math.pi * fly), 0.9 * (1 - fly) - shot.Range * fly)
				end
				local turn = CFrame.Angles(tilt, 0, 0)
				moveCFrames[n] = facing * CFrame.new(at) * fitModel(shot.Pool, shot.Root, turn, Vector3.one * size)
			end
			local side = shot.Side
			if side and distance < MUZZLE_BLEND then
				moveCFrames[n] += side * (1 - distance / MUZZLE_BLEND)
			end
		end
	end

	i = effectCount
	while i >= 1 do
		local e = effects[i]
		i -= 1
		local alpha = if e.Duration > 0 then (now - e.Start) / e.Duration else 1
		if alpha >= 1 then
			releaseEffect(e)
		else
			if e.Pool.Placeholder then
				-- Sadece aktif birkaç efektte özellik yazılır (her mobda değil).
				-- Kayan disk büyüyüp solmaz.
				local grow = if e.Moving then 0.5 else alpha
				local diameter = e.Radius * 2 * (if e.Moving then 1 else 0.3 + 0.7 * alpha)
				e.Root.Size = Vector3.new(0.2, diameter, diameter)
				e.Root.Transparency = 0.3 + 0.7 * grow
			end
			n += 1
			local slot = n -- katmanlar n'yi ilerletir
			moveParts[slot] = e.Root
			local anchor = e.Anchor
			if anchor and anchor.Parent then
				-- Yükseklik doğuşta bulunan zeminde kalır; yatayda sahibini takip eder.
				local a = anchor.Position
				e.Position = Vector3.new(a.X + e.OffsetX, e.Position.Y, a.Z + e.OffsetZ)
			end
			if e.Moving then
				local age = now - e.Start
				e.Position = e.Net + e.Velocity * age + e.Error * math.exp(-TRACK_CORRECTION * age)
			end
			local motion = e.Motion
			if motion and now < e.Born then
				moveCFrames[slot] = PARK
				continue
			elseif motion then
				local age = now - e.Born
				local wide, tall =
					EffectMotion.Scale(motion, age, e.Start + e.Duration - now, now + e.Position.Z * 0.13)
				local rotation = if motion.Spin then e.Rotation * CFrame.Angles(0, motion.Spin * age, 0) else e.Rotation
				if motion.Sweep then
					rotation *= CFrame.Angles(0, EffectMotion.Sweep(motion, age), 0)
				end
				if motion.Turns then
					local turn = EffectMotion.Turn(motion, age)
					rotation *= if e.Long then CFrame.Angles(0, 0, turn) else CFrame.Angles(0, turn, 0)
				end
				if motion.Fade then
					e.Root.Transparency = math.clamp(1 - (e.Start + e.Duration - now) / motion.Fade, 0, 1)
				end
				if e.Flash >= 0 then
					local flash = math.max(1 - (now - e.Flash) / CLOUD_FLASH, 0)
					e.Root.Color = e.Pool.Color:Lerp(FLASH_COLOR, flash)
					wide *= 1 + 0.12 * flash
					tall *= 1 + 0.12 * flash
					if flash == 0 then
						e.Flash = -1
					end
				end
				local layers = e.Layers
				if layers then
					local frame = CFrame.new(e.Position) * e.Rotation
					n = EffectLayers.Render(layers, frame, e.Radius, wide, tall, age, moveParts, moveCFrames, n)
				end
				local trail = e.Trail
				if trail and e.Moving then
					local moved = e.Velocity.Magnitude * age
					if moved >= e.TrailAt + trail.Back then
						local at = e.Net + e.Velocity.Unit * e.TrailAt
						e.TrailAt += trail.Every
						local look = ProjectileProtocol.Yaw(e.Velocity)
						spawnLocal(trail.Model, at.X, at.Y + 1, at.Z, look, nil, e.Radius)
					end
				end
				local base = e.Scale
				local grown = if motion.Grow then math.clamp(age / motion.Grow, 0.02, 1) else 1
				local scale =
					Vector3.new(base.X * wide, base.Y * tall, if e.Long then base.Z * grown else base.Z * wide)
				e.Local = fitModel(e.Pool, e.Root, rotation, scale)
				if motion.Bob then
					e.Local += Vector3.new(0, motion.Bob * math.sin(now * 4 + e.Pool.Size.X + e.Key), 0)
				end
				if motion.Drop then
					e.Local += e.Rotation.UpVector * (e.Pool.Size.Y * base.Y * (1 - tall))
				elseif grown < 1 then
					e.Local += e.Rotation.LookVector * (-base.Z * (1 - grown) / 2) -- başı yerinde kalır
				end
			end
			moveCFrames[slot] = CFrame.new(e.Position) * e.Local
		end
	end

	local step = if paused then 0 else frameDt
	for key, orbit in orbits do
		if now - orbit.Seen > ORBIT_TIMEOUT or orbit.Anchor.Parent == nil then
			releaseOrbit(key, orbit)
			continue
		end
		local fix = orbit.Error * math.min(ORBIT_CORRECTION * step, 1)
		orbit.Error -= fix
		orbit.Angle = (orbit.Angle + orbit.Spin * step + fix) % (2 * math.pi)
		if orbit.Arm then
			orbit.OrbitRadius += (orbit.OrbitTarget - orbit.OrbitRadius) * math.min(ARM_RADIUS_SPEED * step, 1)
		end
		local center = orbit.Anchor.Position
		local tide = orbit.Tide
		if tide then
			orbit.Turned += orbit.Spin * step
			for k, root in orbit.Roots do
				local layer = tide[k]
				local reach = (if layer.Inner then orbit.SecondOrbitRadius else orbit.OrbitRadius) + orbit.Radius
				local wide = layer.Size * reach / (orbit.Pool.Size.X / 2)
				local spun = layer.Spin * orbit.Turned
				local tilt = layer.Tilt * (1 + 0.4 * math.sin(now * 1.7 + k))
				n += 1
				moveParts[n] = root
				-- Artan açı sunucudaki gibi +X'ten +Z'ye döner.
				moveCFrames[n] = CFrame.new(
					center.X,
					orbit.Y + TIDE_HEIGHT + 0.2 * math.sin(now * 2.3 + k * 2),
					center.Z
				) * CFrame.Angles(0, -spun * 0.35 + k * 1.9, 0) * CFrame.Angles(tilt, 0, tilt * 0.6) * CFrame.Angles(
					0,
					-spun * 0.65,
					0
				) * fitModel(orbit.Pool, root, CFrame.identity, Vector3.new(wide, 1, wide))
			end
			continue
		end
		local total = #orbit.Roots
		for k, root in orbit.Roots do
			local index, ring, angle, radius = k - 1, orbit.Count, orbit.Angle, orbit.OrbitRadius
			if index >= ring then -- iç halka ters döner
				index, ring, angle, radius = index - ring, total - ring, -angle, orbit.SecondOrbitRadius
			end
			angle += 2 * math.pi * index / ring
			n += 1
			moveParts[n] = root
			if orbit.Arm then
				local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
				-- Yer tutucu oyuncudan uca kadar uzanır; model uçta durur.
				local distance = radius
				if orbit.Pool.Placeholder then
					distance = (radius + orbit.Radius) / 2
					root.Size = Vector3.new(0.5, 0.5, radius + orbit.Radius)
				end
				local position = Vector3.new(center.X, orbit.Y + ARM_HEIGHT, center.Z) + out * distance
				moveCFrames[n] = CFrame.lookAlong(position, out) * orbit.Pool.Offset
				n = ChainSpear.Render(orbit.Extras, position - out * distance, out, radius, moveParts, moveCFrames, n)
				continue
			end
			if orbit.Ball then
				moveCFrames[n] = CFrame.new(center.X, orbit.Y + orbit.Ball, center.Z) * orbit.Pool.Offset
				continue
			end
			if not orbit.Pool.Placeholder then
				-- Kümenin ucu uçuş yönüne bakar; ters dönen iç halkada da.
				local turn = if (index ~= k - 1) == (orbit.Spin >= 0) then -1 else 1
				local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
				local height = ORBIT_MODEL_HEIGHT + ORBIT_WAVE * math.sin(angle + k * 2.4)
				local position = Vector3.new(center.X, orbit.Y + height, center.Z) + out * radius
				moveCFrames[n] = CFrame.lookAlong(position, Vector3.new(-out.Z, 0, out.X) * turn) * orbit.Local
				continue
			end
			moveCFrames[n] = CFrame.new(
				center.X + math.cos(angle) * radius,
				orbit.Y,
				center.Z + math.sin(angle) * radius
			) * FLAT * orbit.Pool.Offset
		end
	end

	n = ArrowCharge.Render(now, moveParts, moveCFrames, n)
	n = RecoilWeapon.Render(now, moveParts, moveCFrames, n)
	n = HeldSpear.Render(now, moveParts, moveCFrames, n)
	n = ShearCut.Render(now, moveParts, moveCFrames, n, PARK)
	n = SoulVfxKit.Render(now, moveParts, moveCFrames, n, PARK)
	n = ArchwizardVFX.Render(now, moveParts, moveCFrames, n, PARK)
	n = DevilChildVFX.Render(now, moveParts, moveCFrames, n, PARK)
	n = HalfColdVFX.Render(now, moveParts, moveCFrames, n, PARK)
	n = StrongestVFX.Render(now, moveParts, moveCFrames, n, PARK)
	n = ThunderclapVFX.Render(now, moveParts, moveCFrames, n, PARK)
	n = InsectPillarVFX.Render(now, moveParts, moveCFrames, n, PARK)
	n = CrowNinjaVFX.Render(now, moveParts, moveCFrames, n, PARK)
	n = FlamePillarVFX.Render(now, moveParts, moveCFrames, n, PARK)
	n = GodspeedVFX.Render(now, moveParts, moveCFrames, n, PARK)
	n = PirateHunterVFX.Render(now, moveParts, moveCFrames, n, PARK)
	n = LovePillarVFX.Render(now, moveParts, moveCFrames, n, PARK)
	n = PrinceVFX.Render(now, moveParts, moveCFrames, n, PARK)
	n = BlastGodVFX.Render(now, moveParts, moveCFrames, n, PARK)
	TelegraphRenderer.Render(now)

	for k = 1, parkCount do
		n += 1
		moveParts[n] = parkQueue[k]
		moveCFrames[n] = PARK
		parkQueue[k] = nil
	end
	parkCount = 0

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

-- Son çağrıdan beri alınan kayıtlar ve şu an çizilenler; çağrı sayaçları sıfırlar.
function ProjectileRenderer.TakeStats(_self: typeof(ProjectileRenderer))
	local copy = table.clone(stats)
	stats.Spawned, stats.Ended, stats.Effects, stats.Bytes = 0, 0, 0, 0
	return { Spawned = copy.Spawned, Ended = copy.Ended, Effects = copy.Effects, Bytes = copy.Bytes, Flying = shotCount }
end

function ProjectileRenderer:Init()
	local folder = Instance.new("Folder")
	folder.Name = "ProjectileModels"
	shotPools[0] = buildPool(folder, "Projectiles", "Default", DEFAULT_POOL_SIZE, projectilePlaceholder)
	for index, name in Config.Visuals.Projectiles do
		local size = SHOT_POOL_SIZES[name] or MAX_SHOTS
		local flipModel = SHOT_FLIPS[name]
		shotPools[index] = if flipModel
			then buildPool(folder, "Effects", flipModel, size, projectilePlaceholder)
			else buildPool(folder, "Projectiles", name, size, projectilePlaceholder)
	end
	effectPools[0] = buildPool(folder, "Effects", "Default", EFFECT_POOL_SIZE, effectPlaceholder)
	for index, name in Config.Visuals.Effects do
		local size = EFFECT_POOL_SIZES[name] or EFFECT_POOL_SIZE
		effectPools[index] = buildPool(folder, "Effects", name, size, effectPlaceholder)
	end
	EffectLayers.Init(function(name)
		return effectPools[effectNumbers[name]]
	end, giveBack, fitModel)
	ChainSpear.Init(function(name)
		return effectPools[effectNumbers[name]]
	end, giveBack, fitModel)
	HeldSpear.Init(function(name)
		return effectPools[effectNumbers[name]]
	end, giveBack, fitModel)
	ShearCut.Init(function(name)
		return effectPools[effectNumbers[name]]
	end, giveBack, fitModel)
	RecoilWeapon.Init(function(name)
		return effectPools[effectNumbers[name]]
	end, giveBack, fitModel)
	ArrowCharge.Init(function(name)
		return effectPools[effectNumbers[name]]
	end, function()
		local spark = Instance.new("Part")
		spark.Name = "ChargeSpark"
		spark.Size = Vector3.new(0.14, 0.24, 0.14)
		spark.Material = Enum.Material.Neon
		spark.Anchored = true
		spark.CFrame = PARK
		ModelTemplate.QuietPart(spark)
		spark.Parent = folder
		return spark
	end, giveBack, fitModel)
	SoulVfxKit.Init(folder, PARK)
	ArchwizardVFX.Init(folder, PARK)
	BlastGodVFX.Init(folder, PARK)
	DevilChildVFX.Init(folder, PARK)
	HalfColdVFX.Init(folder, PARK)
	StrongestVFX.Init(folder, PARK)
	ThunderclapVFX.Init(folder, PARK)
	InsectPillarVFX.Init(folder, PARK)
	CrowNinjaVFX.Init(folder, PARK)
	FlamePillarVFX.Init(folder, PARK)
	GodspeedVFX.Init(folder, PARK)
	PirateHunterVFX.Init(folder, PARK)
	PrinceVFX.Init(folder, PARK)
	LovePillarVFX.Init(folder, PARK)
	SoulMesh.Init(folder, PARK)
	updateGlow()
	Lighting:GetPropertyChangedSignal("ExposureCompensation"):Connect(updateGlow)
	folder.Parent = workspace
	TelegraphRenderer.Init(folder)

	local function watch(player: Player)
		player.CharacterAdded:Connect(refreshGroundFilter)
		player.CharacterRemoving:Connect(function()
			task.defer(refreshGroundFilter)
		end)
	end
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function()
		task.defer(refreshGroundFilter)
	end)
	refreshGroundFilter()

	Remotes.ProjectileEvents.OnClientEvent:Connect(function(packet: buffer)
		if typeof(packet) ~= "buffer" then
			return
		end
		stats.Bytes += buffer.len(packet)
		ProjectileProtocol.Decode(packet, handlers)
	end)
end

function ProjectileRenderer:Start()
	local runState = ReplicatedStorage:WaitForChild("RunState")
	paused = runState:GetAttribute("Paused") == true
	runState:GetAttributeChangedSignal("Paused"):Connect(function()
		paused = runState:GetAttribute("Paused") == true
	end)
	RunService.PreRender:Connect(function(dt)
		debug.profilebegin("Swarm.ProjectileRenderer")
		render(dt)
		debug.profileend()
	end)
end

return ProjectileRenderer
