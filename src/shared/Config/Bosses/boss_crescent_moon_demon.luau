--!strict
-- İkinci ara boss: The Demon of the Crescent Moon (kılıççı). Sadece Hard ve Insane'de 4:30'da gelir
-- (Config/Waves). Saldırı şeması Ekin'in, değerler Ekin'in onayıyla. İki faz:
-- 1. faz: hilal kesik, ay dansı (3 hızlı darbe + geniş kesik), delici atılma, ay düşüşü (rastgele oyuncuya iner).
-- 2. faz (%50): hız x1.25, bekleme x0.8. Delici atılmanın yerini 3'lü takip atılması, ay düşüşünün yerini
-- gecikmeli infaz kesiği alır; hilal yağmuru ve dönen kılıç eklenir.
-- İki fazda da: büyük yarım ay kesik (great_slash) ve 8 yatay hilallik kesik barajı (slash_barrage).
-- Hasar ve bekleme ayrıca zorluk çarpanlarıyla (Config/Difficulty: Hard x1.2, Insane x1.4).
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.BossConfig = {
	Id = "boss_crescent_moon_demon",
	DisplayNameKey = "Boss.CrescentMoonDemon.Name",
	ModelName = "CrescentMoonDemon",
	Kind = "MidBoss",
	MaxHealth = 7000,
	MoveSpeed = 10,
	ContactDamage = 20,
	HitboxRadius = 4.5,
	XpDrop = 100,
	GoldDrop = 60,
	ChestDrops = 2,
	-- Can yenileme (Ekin: Upper Moon < Crescent < Demon Lord). Kurallar Demon Lord ile aynı (BossRunner).
	Regen = {
		Rate = 0.0015, -- saniyede canın %0.15'i
		FastMultiplier = 2,
		Window = 3,
		ThresholdPerPlayer = 100,
		PauseTime = 5,
		MaxPerPhase = 0.12,
	},
	Attacks = {
		-- Crescent Slash: hedefe doğru 10 stud genişliğinde hilal, 45 stud uçar. Range = kullanma mesafesi.
		{
			Id = "crescent_slash",
			Cooldown = 4,
			Damage = 28,
			Range = 35,
			Telegraph = 0.8,
			Shape = "Line",
			Width = 10,
			ProjectileSpeed = 50,
			ProjectileRange = 45,
		},
		-- Moon Dance: önündeki koniye 3 hızlı darbe, sonra geniş yatay kesik (son vuruş).
		{
			Id = "moon_dance",
			Cooldown = 5.5,
			Damage = 12, -- ilk 3 darbe, vuruş başına
			Range = 12,
			Telegraph = 0.7,
			Shape = "Cone",
			Angle = 90,
			Hits = 4,
			HitInterval = 0.3,
			FinalDamage = 24,
			FinalAngle = 180,
			FinalRange = 18,
		},
		-- Piercing Moon: hedefe doğru 35 stud ani atılma.
		{
			Id = "piercing_moon",
			Cooldown = 5,
			Damage = 30,
			Range = 35,
			Telegraph = 0.8,
			Shape = "Line",
			Width = 5,
			DashSpeed = 70,
		},
		-- Moonfall: rastgele bir oyuncunun yerine sıçrar, 12 stud alana dikey vuruş.
		{
			Id = "moonfall",
			Cooldown = 9,
			Damage = 35,
			Range = 60,
			Telegraph = 1.6,
			Shape = "Circle",
			Width = 12, -- iniş halkasının yarıçapı
			LeapTime = 0.6,
			TargetRandom = true,
		},
		-- 2. faz. Crescent Barrage: her yöne 16 hilal.
		{
			Id = "crescent_barrage",
			Cooldown = 9,
			Damage = 20, -- hilal başına
			Range = 40,
			Telegraph = 1.2,
			Shape = "Circle",
			Count = 16,
			ProjectileSpeed = 40,
			ProjectileRange = 50,
		},
		-- Moon Wheel: dönerek kovalar (oyuncudan yavaş), 3 sn boyunca 0,5 sn'de bir 9 stud alana vurur.
		{
			Id = "moon_wheel",
			Cooldown = 10,
			Damage = 9, -- vuruş başına
			Range = 9, -- alan yarıçapı (ve kullanma mesafesi)
			Telegraph = 0.9,
			Shape = "Circle",
			Hits = 6,
			HitInterval = 0.5,
			MoveMultiplier = 1,
		},
		-- Lunar Execution: her oyuncunun durduğu yere 40 x 14 stud gecikmeli kesik.
		{
			Id = "lunar_execution",
			Cooldown = 10,
			Damage = 45,
			Range = 60,
			Telegraph = 1.8,
			Shape = "Line",
			Width = 14,
			ProjectileRange = 40, -- kesiğin boyu
		},
		-- Moon Pursuit: art arda 3 atılma, her birinde yeniden nişan.
		{
			Id = "moon_pursuit",
			Cooldown = 8,
			Damage = 22, -- atılma başına
			Range = 30,
			Telegraph = 0.8,
			Shape = "Line",
			Width = 6,
			DashSpeed = 80,
			Hits = 3,
			HitInterval = 0.5,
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
	-- Seçim: hazır ve menzildeki saldırılardan en uzun süredir bekleyen (BossRunner); eşitlikte bu liste sırası.
	Phases = {
		{
			HealthPercent = 1,
			MoveSpeedMultiplier = 1,
			Attacks = { "crescent_slash", "moon_dance", "piercing_moon", "moonfall", "great_slash", "slash_barrage" },
		},
		{
			HealthPercent = 0.5,
			MoveSpeedMultiplier = 1.25,
			CooldownMultiplier = 0.8,
			Attacks = {
				"crescent_slash",
				"moon_dance",
				"moon_pursuit",
				"lunar_execution",
				"crescent_barrage",
				"moon_wheel",
				"great_slash",
				"slash_barrage",
			},
		},
	},
}

return config
