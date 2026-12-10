--!strict
-- Stat tavanları ve tabanları. Toplam stat (taban + kart + ekipman + Soul) bu sınırlara kırpılır.
-- Bir pasif kartın TÜM statları tavandaysa kart seviye atlama havuzundan çıkar.
-- Değerler başlangıç değeridir, dengeyi Kişi 2 ayarlar.
local Types = require(script.Parent.Parent.Types)

local rules: Types.StatRules = {
	Caps = {
		DamageReduction = 0.5, -- en fazla %50 hasar azaltma
		CritChance = 1, -- %100
		AttackSpeed = 2, -- +%200
		MoveSpeed = 1, -- +%100
		ProjectileCount = 5, -- +5 mermi
		Area = 2, -- +%200 alan
		PickupRange = 40, -- stud
		Luck = 3,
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
	},
	BaseWalkSpeed = 16,
}

return rules
