--!strict
-- Run içi ilerleme: takım XP'si, seviye atlama, kart seçimi ve kart nadirliği.
-- Değerler başlangıç değeridir, dengeyi Kişi 2 ayarlar.
local Types = require(script.Parent.Parent.Types)

local settings: Types.ProgressionSettings = {
	-- Gereken XP = (XpBase + XpPerLevel * (seviye - 1)) * (1 + XpScalePerExtraPlayer * (oyuncu - 1))
	-- Hedef: 10 dk'lık run'da ~50 kart. Bir silah evo + Lv10 = 11 kart; 3 full silah + 3 evo'suz silah +
	-- pasifler ya da az pasifle 6 evo buna sığar. Evo sayısı sınırsızdır.
	XpBase = 5,
	XpPerLevel = 5.5,
	XpScalePerExtraPlayer = 0.5,

	PickTimeout = 20,
	CardOptions = 3,
	-- Kart çekiliş ağırlıkları: pasif kart 1'dir, 2 = iki kat sık çıkar. Garanti değildir.
	-- Evrim kartı ağırlıktan bağımsızdır (hazır olunca her zaman teklif edilir).
	NewWeaponWeight = 2,
	UpgradeWeaponWeight = 2,
	MaxWeapons = 6,
	WeaponMaxLevel = 10,
	MaxPassives = 6,
	MaxOrbs = 300,

	-- Toplamın 100 olması gerekmez; oranlar istemciye yüzde olarak gösterilebilir (CardRarity.Odds).
	-- Kart nadirlikleri plan F1-5'e göre Common..Legendary; Mythic kartı şimdilik çıkmaz (ağırlık 0).
	RarityWeights = { Common = 50, Uncommon = 25, Rare = 15, Epic = 7, Legendary = 3, Mythic = 0 },
	RarityBonusMultiplier = { Common = 1, Uncommon = 1.3, Rare = 1.6, Epic = 2.0, Legendary = 2.5, Mythic = 3 },
	LuckRarityScaling = 1,
}

return settings
