--!strict
-- F2-1 ara boss: Upper Moon Warrior (yakın dövüşçü). Her saldırıdan önce yerde okunabilir uyarı (0.6-1 sn).
--   shockwave: etrafında büyüyen halka, sonra şok dalgası.
--   combo: önündeki koniye 3'lü yumruk (ilk vuruş 0.6 sn uyarıdan sonra, sonra 0.35 sn arayla).
--   dash: hedefe doğru kırmızı şerit, sonra şerit boyunca gerçekten koşarak atılır.
-- %50 canın altında hızlanır: hareket ×1.3, bekleme süreleri ×0.75 (uyarı süreleri aynı kalır).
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
		{ Id = "shockwave", Cooldown = 8, Damage = 25, Range = 16, Telegraph = 1.0, Shape = "Circle" },
		{
			Id = "combo",
			Cooldown = 4,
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
			Cooldown = 6.5,
			Damage = 30,
			Range = 40, -- şerit boyu = koşu mesafesi
			Telegraph = 0.8,
			Shape = "Line",
			Width = 6,
			DashSpeed = 60, -- 40 stud ~0.67 sn'de
		},
		-- Yumruk yağmuru: boss durur, en yakın oyuncuya kilitlenir, 2,2 sn'de 12 yumruk; her yumruktan o anki
		-- hedefe (±8° sapma) bir mermi çıkar. Range = kullanma mesafesi.
		{
			Id = "fist_barrage",
			Cooldown = 10,
			Damage = 5, -- mermi başına
			Range = 30,
			Telegraph = 0.8,
			Shape = "Line",
			Width = 5,
			Hits = 12,
			HitInterval = 0.2, -- motor 15 Hz: 0,15 zaten 0,2'ye yuvarlanıyordu; uyarı şeridi süreyle eşleşsin
			Persist = true, -- tek şerit uyarısı, yumruk başına ayrı uyarı yok
			ProjectileSpeed = 45,
			ProjectileRange = 45,
		},
		-- Zıplayıp yere vurma: 0,6 sn çömelme + 0,8 sn havada, hedefin yerine iner (Range = kullanma mesafesi).
		{
			Id = "leap_slam",
			Cooldown = 12,
			Damage = 35,
			Range = 40,
			Telegraph = 1.4,
			Shape = "Circle",
			Width = 22, -- iniş halkasının yarıçapı
			LeapTime = 0.8,
		},
	},
	-- Faz listesindeki sıra önceliktir: menzildeyse önce şok dalgası, sonra kombo, sonra yumruk yağmuru, sonra zıplama, sonra atılma.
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
}

return config
