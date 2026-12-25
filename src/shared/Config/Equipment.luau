--!strict
-- Ekipman sistemi (iş planı F3-5). Sayılar başlangıç değeridir, dengeyi Kişi 2 ayarlar.
-- Item'lar profilde kısa formatta durur ({ Id, Rarity, Level, Seed }); statlar tohumdan
-- Progression/Equipment.Stats ile yeniden üretilir:
--   stat sayısı = StatsPerRarity[nadirlik] (StatPool'dan, tekrarsız)
--   değer = StatRanges[stat] aralığında rastgele x RarityPower[nadirlik] x (1 + LevelPower x (Level - 1))
-- Her item'ın tek nadirliği vardır (Config/Items Rarity); hangi chest'ten çıktığı: Config/Chests.
local Types = require(script.Parent.Parent.Types)

local settings: Types.EquipmentSettings = {
	Slots = { "Head", "Body", "Hands", "Feet", "Ring", "Amulet" },
	VisibleSlots = { "Head", "Body", "Hands", "Feet" }, -- yüzük ve kolye karakterde görünmez (Ekin)
	StatsPerRarity = { Common = 1, Rare = 2, Epic = 2, Legendary = 3, Mythic = 3 },
	RarityPower = { Common = 1, Rare = 1.3, Epic = 1.7, Legendary = 2.2, Mythic = 2.8 },
	-- Sıradan, Seviye 1 değer aralığı. Oranlar 0.03 = +%3; MaxHealth ve PickupRange düz sayı.
	StatRanges = {
		Damage = { Min = 0.02, Max = 0.04 },
		AttackSpeed = { Min = 0.02, Max = 0.04 },
		MoveSpeed = { Min = 0.01, Max = 0.03 },
		CritChance = { Min = 0.01, Max = 0.02 },
		CritDamage = { Min = 0.05, Max = 0.1 },
		MaxHealth = { Min = 5, Max = 10 },
		DamageReduction = { Min = 0.01, Max = 0.02 },
		PickupRange = { Min = 1, Max = 2 },
		Luck = { Min = 0.05, Max = 0.1 },
		Area = { Min = 0.02, Max = 0.04 },
	},
	LevelPower = 0.06, -- her seviye taban değere +%6 (Ekin: 0.1)
	MaxLevel = 15, -- 10 -> 15: altın uzun süre harcanacak yer bulsun (Efe). Common ~9.400, Mythic ~141.000 altın
	-- Seviye N -> N+1 maliyeti: Base x Rarity[nadirlik] x Growth^(N-1), altın
	UpgradeCost = {
		Base = 50,
		Growth = 1.35,
		Rarity = { Common = 1, Rare = 2, Epic = 4, Legendary = 8, Mythic = 15 },
	},
	-- Satış: SellGold[nadirlik] + yükseltmeye harcanan altının SellRefund kadarı
	SellGold = { Common = 5, Rare = 15, Epic = 50, Legendary = 200, Mythic = 800 },
	SellRefund = 0.5,
}

return settings
