--!strict
-- F2-1 ara boss: Upper Moon Warrior (yakın dövüşçü). Her saldırıdan önce yerde okunabilir uyarı (0.6-1 sn).
--   shockwave: etrafında büyüyen halka, sonra şok dalgası.
--   combo: önündeki koniye 3'lü yumruk (ilk vuruş 0.6 sn uyarıdan sonra, sonra 0.35 sn arayla).
--   dash: hedefe doğru kırmızı şerit, sonra şerit boyunca gerçekten koşarak atılır.
-- Zıplama en uzaktaki oyuncuya iner (mesafe sınırı yok).
-- %50 canın altında hızlanır: hareket ×1.3, bekleme süreleri ×0.75 (uyarı süreleri aynı kalır).
-- Hard: 2. faz %60'ta, atılma art arda 2 kez. Insane: Hard'dakiler + %25'te 3. faz (hareket x1.5, 5'li
-- kombo, zıplama önce en uzağa sonra sıradaki en uzağa). Hasar ve bekleme zorluk çarpanlarıyla (Config/Difficulty).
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
			Count = 2, -- yumruk başına mermi
			Persist = true, -- tek koni uyarısı, yumruk başına ayrı uyarı yok
			ProjectileSpeed = 60,
			ProjectileRange = 60,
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
		-- Insane 3. faz: 5 vuruşlu kombo ve iki kez zıplama (her zıplama tam uyarılı).
		{
			Id = "combo_p3",
			Cooldown = 3,
			Damage = 12,
			Range = 16,
			Telegraph = 0.6,
			Shape = "Cone",
			Angle = 120,
			Hits = 5,
			HitInterval = 0.35,
		},
		{
			Id = "leap_slam_p3",
			Cooldown = 9,
			Damage = 35,
			Range = 1000,
			TargetFarthest = true,
			Telegraph = 1.9,
			Shape = "Circle",
			Width = 22,
			LeapTime = 0.8,
			Hits = 2, -- önce en uzaktaki, sonra sıradaki en uzak oyuncu
		},
	},
	-- Seçim: hazır ve menzildeki saldırılardan en uzun süredir bekleyen (BossRunner); eşitlikte bu liste sırası.
	Phases = {
		{
			HealthPercent = 1,
			MoveSpeedMultiplier = 1,
			Attacks = { "shockwave", "combo", "fist_barrage", "leap_slam", "dash" },
		},
		{
			HealthPercent = 0.5,
			MoveSpeedMultiplier = 1.3,
			CooldownMultiplier = 0.75,
			Attacks = { "shockwave", "combo", "fist_barrage", "leap_slam", "dash" },
		},
	},
	DifficultyOverrides = {
		Hard = {
			Attacks = { dash = { Hits = 2, HitInterval = 0.5 } },
			Phases = {
				{
					HealthPercent = 1,
					MoveSpeedMultiplier = 1,
					Attacks = { "shockwave", "combo", "fist_barrage", "leap_slam", "dash" },
				},
				{
					HealthPercent = 0.6,
					MoveSpeedMultiplier = 1.3,
					CooldownMultiplier = 0.75,
					Attacks = { "shockwave", "combo", "fist_barrage", "leap_slam", "dash" },
				},
			},
		},
		Insane = {
			Attacks = { dash = { Hits = 2, HitInterval = 0.5 } },
			Phases = {
				{
					HealthPercent = 1,
					MoveSpeedMultiplier = 1,
					Attacks = { "shockwave", "combo", "fist_barrage", "leap_slam", "dash" },
				},
				{
					HealthPercent = 0.6,
					MoveSpeedMultiplier = 1.3,
					CooldownMultiplier = 0.75,
					Attacks = { "shockwave", "combo", "fist_barrage", "leap_slam", "dash" },
				},
				{
					HealthPercent = 0.25,
					MoveSpeedMultiplier = 1.5,
					CooldownMultiplier = 0.75,
					Attacks = { "shockwave", "combo_p3", "fist_barrage", "leap_slam_p3", "dash" },
				},
			},
		},
	},
}

return config
