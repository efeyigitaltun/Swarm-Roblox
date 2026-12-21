--!strict
-- Swarm motorunun genel ayarları. Performans bütçesi CLAUDE.md'de.
local Types = require(script.Parent.Parent.Types)

local settings: Types.SwarmSettings = {
	TickRate = 15,
	MaxMobs = 150,
	SpawnRadiusMin = 45,
	SpawnRadiusMax = 60,
	-- Hiçbir oyuncunun bu kadar (stud) yakınında mob doğmaz; co-op'ta herkese bakılır. Oyuncu duvar dibinde
	-- ya da köşedeyken halka noktası alana kırpılıp dibine düşmesin diye.
	SpawnSafeDistance = 35,
	-- Dalga mobu doğduktan sonra bu kadar sn temas hasarı vermez.
	SpawnContactGrace = 1,
	DespawnDistance = 110,
	ContactRange = 1.5,
	ContactDamageInterval = 1,
	GridCellSize = 5,
	SeparationStrength = 1,
	SeparationIterations = 3,
	DefaultWaveSet = "waves_test",
	MaxRenderedMobs = 120,
	MinRenderedMobs = 40,
	QualityLowFps = 28,
	QualityHighFps = 45,
	QualityStep = 10,
	QualityCheckInterval = 2,
	RenderRefreshInterval = 0.2,
	AnimationDistance = 30,
	-- Normal mob modelleri (assets/Mobs) istemcide bu kadar büyütülür. Sadece görsel: vuruş alanı
	-- (HitboxRadius) değişmez, bosslar hariç (Osman: moblar 1.5 kat).
	MobModelScale = 1.5,
	-- Boss modelleri (assets/Bosses) istemcide bu kadar büyütülür. Sadece görsel: vuruş alanı ve saldırı
	-- menzilleri değişmez (Osman: bosslar büyüsün).
	BossModelScale = 1.5,
	MaxAnimatedMobs = 16,
	-- Büyük moblar (istemcideki model boyu bu kadar stud ve üstü; şu an Giant Demon ~12.4): uzaktan da göründüğü
	-- için animasyonları LargeAnimationDistance'a kadar oynar ve küçük mobların bütçesinden ayrı, en fazla
	-- MaxAnimatedLargeMobs tanesinde. Bütçe dışında kalan büyük mobun pozu donar, T-poza dönmez.
	LargeMobHeight = 7,
	LargeAnimationDistance = 90,
	MaxAnimatedLargeMobs = 6,
	-- İstemci: sunucuda bir tick'te bundan (stud) fazla yer değiştiren mob kaydırılmaz, yerine konur (geride
	-- kalıp oyuncunun yanına alınan mob haritada süzülerek geçmesin). En hızlı atılma ~6 stud/tick.
	InterpolationSnapDistance = 15,
	MaxProjectiles = 300,
	DefaultWeapon = "weapon_kunai",
	MainBossStopsWaves = true,
	-- Ara boss canlı olduğu sürece (ve doğduktan sonra en az Duration sn) dalga mobu doğuş hızı RateMultiplier,
	-- sahadaki dalga mobu sınırı MaxAliveMultiplier ile çarpılır (Ekin: sadece boss yaşarken, ikisi de yarıya).
	-- Önceden doğmuş moblar silinmez. Bir boss ölmeden sıradaki boss gelmez.
	MidBossSpawnSlowdown = { Duration = 0, RateMultiplier = 0.5, MaxAliveMultiplier = 0.5 },
	-- Bir boss öldükten sonra sıradaki boss en erken bu kadar sn sonra gelir (Ekin: en az 1 dk).
	MinBossGap = 60,
	-- Sıradaki boss gelemiyorsa (önceki boss canlı ya da MinBossGap dolmadı) dalga saati bossun Time'ından
	-- bu kadar sn önce bekler: o andaki dalgalar sürer, boss gelebilir olunca saat devam eder ve boss
	-- öncesi nefes (dalga boşluğu) korunur. Dalgalar boss gecikse de ileri kaçmaz.
	BossWaveHold = 10,
	-- Oyuncu sayısına göre (1, 2, 3, 4 oyuncu). Başlangıç değerleri, dengeyi Kişi 2 ayarlar.
	PlayerScaling = {
		MobHealth = { 1, 1.5, 2, 2.5 },
		BossHealth = { 1, 1.8, 2.6, 3.4 },
		SpawnRate = { 0.85, 1.19, 1.53, 1.87 }, -- Ekin: bütün moblar %15 seyrek (1 / 1.4 / 1.8 / 2.2 x 0.85)
		MaxAlive = { 1, 1.3, 1.6, 1.9 },
	},
}

return settings
