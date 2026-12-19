--!strict
-- F2-1 ara boss: Upper Moon Warrior (yakın dövüşçü). Her saldırıdan önce yerde okunabilir uyarı (0.6-1 sn).
--   shockwave: etrafında büyüyen halka, sonra şok dalgası.
--   combo: önündeki koniye 3'lü yumruk (ilk vuruş 0.6 sn uyarıdan sonra, sonra 0.35 sn arayla).
--   dash: hedefe doğru kırmızı şerit, sonra şerit boyunca gerçekten koşarak atılır.
--   great_slash: tek, çok büyük yarım ay kesik (mermi). slash_barrage: art arda 8 yatay geniş hilal (mermi).
-- Zıplama en uzaktaki oyuncuya iner (mesafe sınırı yok).
-- Hard/Insane: atılma art arda 2 kez; hasar ve bekleme zorluk çarpanlarıyla (Config/Difficulty).
-- Hedef: 4 kişide 60-90 sn'de ölmesi (oyuncu sayısı çarpanı Config.Swarm.PlayerScaling.BossHealth).
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.BossConfig = {
	Id = "boss_upper_moon_warrior",
	DisplayNameKey = "Boss.UpperMoonWarrior.Name",
	ModelName = "UpperMoonWarrior",
	Kind = "MidBoss",
	MaxHealth = 3600,
	MoveSpeed = 8,
	ContactDamage = 15,
	HitboxRadius = 4,
	XpDrop = 60,
	GoldDrop = 30,
	ChestDrops = 2,
	-- Can yenileme (Ekin: Upper Moon < Crescent < Demon Lord). Kurallar Demon Lord ile aynı (BossRunner).
	Regen = {
		Rate = 0.001, -- saniyede canın %0.1'i
		FastMultiplier = 2,
		Window = 3,
		ThresholdPerPlayer = 100,
		PauseTime = 5,
		MaxPerPhase = 0.1,
	},
	Attacks = {
		{ Id = "shockwave", Cooldown = 6, Damage = 25, Range = 16, Telegraph = 1.0, Shape = "Circle" },
		{
			Id = "combo",
			Cooldown = 3,
			Damage = 12, -- vuruş başına
			Range = 16,
			Telegraph = 0.6,
			Shape = "Cone",
			Angle = 120,
			Hits = 3,
			HitInterval = 0.35,
		},
		{
			Id = "dash",
			Cooldown = 4.9,
			Damage = 30,
			Range = 40, -- şerit boyu = koşu mesafesi
			Telegraph = 0.8,
			Shape = "Line",
			Width = 6,
			DashSpeed = 60, -- 40 stud ~0.67 sn'de
		},
		-- Yumruk yağmuru: boss durur, en yakın oyuncuya kilitlenir, 2,2 sn'de 12 yumruk; her yumruktan kilitli
		-- yöndeki 50°'lik koninin içine 2 mermi çıkar. Range = kullanma mesafesi.
		{
			Id = "fist_barrage",
			Cooldown = 7.5,
			Damage = 5, -- mermi başına
			Range = 40,
			Telegraph = 0.8,
			Shape = "Cone",
			Angle = 50, -- mermiler kilitli yöndeki bu koninin içine rastgele dağılır
			Hits = 12,
			HitInterval = 0.2, -- motor 15 Hz: 0,15 zaten 0,2'ye yuvarlanıyordu; uyarı konisi süreyle eşleşsin
			Count = 3, -- yumruk başına mermi (Ekin: baraj daha sık; 2 -> 3)
			Persist = true, -- tek koni uyarısı, yumruk başına ayrı uyarı yok
			ProjectileSpeed = 60,
			ProjectileRange = 60,
			ProjectileRadius = 2, -- Ekin: yumruklar daha geniş (1.2 -> 2)
		},
		-- Zıplayıp yere vurma: 1,1 sn çömelme + 0,8 sn havada, en uzaktaki oyuncunun yerine iner (Ekin: bosstan
		-- kaçıp uzaktan vurmak güvenli olmasın). Mesafe sınırı yok.
		{
			Id = "leap_slam",
			Cooldown = 9,
			Damage = 35,
			Range = 1000,
			TargetFarthest = true,
			Telegraph = 1.9, -- Ekin: kaçılabilsin (22+1,5 stud ~1,5 sn koşu + ~0,4 sn tepki)
			Shape = "Circle",
			Width = 22, -- iniş halkasının yarıçapı
			LeapTime = 0.8,
		},
		-- Great Slash: boss durur, önüne geniş şerit uyarısı; sonra tek, çok büyük yarım ay kesik uçar.
		-- Range = kullanma mesafesi, şerit boyu = ProjectileRange.
		{
			Id = "great_slash",
			Cooldown = 10,
			Damage = 40,
			Range = 35,
			Telegraph = 1.2,
			Shape = "Line",
			Width = 24, -- kesiğin genişliği (vuruş yarıçapı 12)
			ProjectileSpeed = 45,
			ProjectileRange = 55,
		},
		-- Slash Barrage: en yakın oyuncuya kilitlenir, 2 sn'de 8 yatay geniş hilal; her hilal kilitli yöndeki
		-- 30°'lik koninin içine rastgele açıyla çıkar (yumruk yağmuru gibi tek koni uyarısı).
		{
			Id = "slash_barrage",
			Cooldown = 9,
			Damage = 10, -- hilal başına
			Range = 40,
			Telegraph = 0.8,
			Shape = "Cone",
			Angle = 30, -- ±15°
			Hits = 8,
			HitInterval = 0.25, -- motor 15 Hz: ~0,27 sn
			Persist = true,
			ProjectileSpeed = 55,
			ProjectileRange = 50,
			ProjectileRadius = 6, -- hilal 12 stud genişliğinde
		},
	},
	-- Tek faz (Ekin: ilk ara bossun tek fazı var). Seçim: hazır ve menzildeki saldırılardan en uzun süredir
	-- bekleyen (BossRunner); eşitlikte bu liste sırası.
	Phases = {
		{
			HealthPercent = 1,
			MoveSpeedMultiplier = 1,
			Attacks = { "shockwave", "combo", "fist_barrage", "leap_slam", "dash", "great_slash", "slash_barrage" },
		},
	},
	-- Hard ve Insane: atılma art arda 2 kez (ikincisinden önce 0,5 sn yön uyarısı).
	DifficultyOverrides = {
		Hard = { Attacks = { dash = { Hits = 2, HitInterval = 0.5 } } },
		Insane = { Attacks = { dash = { Hits = 2, HitInterval = 0.5 } } },
	},
}

return config
