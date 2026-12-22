--!strict
-- Stat tavanları ve tabanları. Toplam stat (taban + kart + ekipman + Soul) bu sınırlara kırpılır.
-- Bir pasif kartın TÜM statları tavandaysa kart seviye atlama havuzundan çıkar.
-- Değerler başlangıç değeridir, dengeyi Kişi 2 ayarlar.
local Types = require(script.Parent.Parent.Types)

local rules: Types.StatRules = {
	Caps = {
		DamageReduction = 0.5, -- en fazla %50 hasar azaltma
		CritChance = 1, -- %100
		AttackSpeed = 1.5, -- +%150 (plan F1-6)
		MoveSpeed = 0.8, -- +%80 (plan F1-6)
		ProjectileCount = 2, -- +2 mermi (Ekin: tek atışlı silahlar en fazla x3)
		Area = 1, -- +%100 alan
		PickupRange = 32, -- stud: taban 8 + %300 (plan F1-6)
		Luck = 3,
		LifeSteal = 0.1, -- verilen hasarın en fazla %10'u
		DodgeChance = 0.3, -- %30
		DamageReflect = 2, -- alınan hasarın 2 katı
		BossDamage = 1, -- +%100
		Bounces = 3,
		GoldGain = 1, -- +%100
	},
	Floors = {
		MaxHealth = 1,
		Damage = -0.9,
		AttackSpeed = -0.9,
		MoveSpeed = -0.9,
		CritChance = 0,
		CritDamage = 1,
		DamageReduction = 0,
		PickupRange = 0,
		ProjectileCount = 0,
		Area = -0.9,
		HealthRegen = 0,
		XpGain = 0,
		LifeSteal = 0,
		DodgeChance = 0,
		DamageReflect = 0,
		BossDamage = 0,
		Bounces = 0,
		GoldGain = -0.5, -- altını azaltan Soul (Goddess of Water)
	},
	BaseWalkSpeed = 16,
	IntegerStats = { ProjectileCount = true, Bounces = true },
	LifeStealPerSecond = 5,
	ReflectRadius = 6,
	BounceRange = 15,
	-- Bütün sekmeler ve zincirler (silah, evo, Ricochet kartı; Ekin): ilk vuruş tam hasar, 1. sekme %70,
	-- sonraki her sekme %50 (taban hasara göre, %50'nin altına inmez).
	BounceFirstMultiplier = 0.7,
	BounceRestMultiplier = 0.5,
}

return rules
