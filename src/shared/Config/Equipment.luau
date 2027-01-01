--!strict
-- Ekipman sistemi (iş planı F3-5). Sayılar başlangıç değeridir, dengeyi Kişi 2 ayarlar.
-- Aynı item envanterde tek yuvada birikir (Copies); aynı item'ın statları herkeste aynıdır (Ekin), hesap
-- Progression/Equipment.Stats:
--   stat sayısı = StatsPerRarity[nadirlik] (Config/Items StatPool'un ilk statları)
--   değer = StatRanges[stat] aralığının ortası x RarityPower[nadirlik] x (1 + LevelPower x (Level - 1))
-- Seviye atlamak altın VE aynı eşyanın kopyasını ister (Copies). Silahlar da aynı kopya tablosunu kullanır
-- (Weapons, Progression/WeaponLevel).
-- Her item'ın tek nadirliği vardır (Config/Items Rarity); hangi chest'ten çıktığı: Config/Chests.
local Types = require(script.Parent.Parent.Types)

local settings: Types.EquipmentSettings = {
	Slots = { "Head", "Body", "Hands", "Feet", "Ring", "Amulet" },
	VisibleSlots = { "Head", "Body", "Hands", "Feet" }, -- yüzük ve kolye karakterde görünmez (Ekin)
	-- Sadece bu nadirlikler karakterde görünür (Osman): Sıradan ve Nadir kuşanılınca görünüm değişmez, statları işler.
	VisibleRarities = { Epic = true, Legendary = true, Mythic = true },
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
	MaxLevel = 10,
	-- Seviye N -> N+1 maliyeti: Base x Rarity[nadirlik] x Growth^(N-1), altın
	UpgradeCost = {
		Base = 50,
		Growth = 1.35,
		Rarity = { Common = 1, Rare = 2, Epic = 4, Legendary = 8, Mythic = 15 },
	},
	-- Seviye atlamak için gereken kopya: [nadirlik] = { 2. seviye, 3. seviye ... 10. seviye } (Ekin).
	-- Üst nadirlikler çok seyrek düştüğü için az ister.
	Copies = {
		Common = { 2, 2, 2, 2, 2, 2, 2, 2, 2 },
		Uncommon = { 1, 1, 1, 1, 1, 1, 1, 1, 1 },
		Rare = { 1, 1, 1, 1, 1, 1, 1, 1, 1 },
		Epic = { 0, 0, 1, 0, 1, 0, 1, 0, 1 },
		Legendary = { 0, 0, 0, 0, 1, 0, 0, 0, 1 },
		Mythic = { 0, 0, 0, 0, 0, 0, 0, 0, 1 },
	},
	-- Satış: SellGold[nadirlik] + yükseltmeye harcanan altının SellRefund kadarı
	SellGold = { Common = 5, Rare = 15, Epic = 50, Legendary = 200, Mythic = 800 },
	SellRefund = 0.5,
	-- Silahın kalıcı seviyesi (lobide; run içindeki kart seviyesinden ayrı). En fazla seviye MaxLevel,
	-- maliyet UpgradeCost Base ve Growth ile. Evrimi de aynı bonusu alır.
	Weapons = {
		DamagePerLevel = 0.02, -- her seviye silahın hasarına +%2 (10. seviyede +%18)
		CostRarity = { Common = 1, Uncommon = 1.5, Rare = 2, Epic = 4, Legendary = 8 },
		CopyGold = { Common = 25, Uncommon = 75, Rare = 200, Epic = 600, Legendary = 1800 }, -- son seviyeden sonra gelen kopya
	},
}

return settings
