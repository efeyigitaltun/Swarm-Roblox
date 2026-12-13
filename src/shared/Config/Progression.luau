--!strict
-- Run içi ilerleme: takım XP'si, seviye atlama, kart seçimi ve kart nadirliği.
-- Değerler başlangıç değeridir, dengeyi Kişi 2 ayarlar.
local Types = require(script.Parent.Parent.Types)

local settings: Types.ProgressionSettings = {
	-- Gereken XP = (XpBase + XpPerLevel * (seviye - 1)) * (1 + XpScalePerExtraPlayer * (oyuncu - 1))
	-- Hedef: 10 dk'lık run'da ~48 kart. Bir silahı evrimleştirmek 6 kart (alma, 4 yükseltme, evrim), evrim
	-- sonrası seviye yok; 6 evo = 35 kart (ilk silah hazır gelir). Evo sayısı sınırsızdır, 6 evo yapan az pasif alır.
	XpBase = 5,
	XpPerLevel = 7.5,
	XpScalePerExtraPlayer = 0.5,

	PickTimeout = 20,
	CardOptions = 3,
	-- Kart çekiliş ağırlıkları: pasif kart 1'dir, 1.7 = %70 daha sık çıkar. Garanti değildir.
	-- Evrim kartı ağırlıktan bağımsızdır (hazır olunca her zaman teklif edilir).
	NewWeaponWeight = 1.7,
	UpgradeWeaponWeight = 1.7,
	MaxWeapons = 6,
	-- İlk 4 seviyede her kart teklifinde en az 1 silah kartı garanti (yoksa son kart silah kartıyla değişir).
	-- Hep silah alan oyuncunun 10. seviyeye kadar evo açma ihtimali: garanti yokken ~%31, ilk 4 seviye ~%50,
	-- 6 seviye ~%70, 10 seviye %100 (simülasyon, 4 silah ve 11 pasif havuzu). Hedef ~%50.
	-- Evo için sınır yok: garanti ek seçim vermez, 10. seviyeye kadar en fazla 1 evo açılabilir (9 seçim;
	-- ikinci evo en erken 12. seviye). Ek seçim ya da çift seviye veren bir şey eklenirse yeniden hesaplanmalı.
	EarlyWeaponGuaranteeLevels = 4,
	-- İlk 12 seviye atlamada (13. seviyeye kadar) en fazla 1 evo hedefi, sert sınır olmadan: oyuncu bir silahını
	-- evrimleştirdiyse 13. seviyeye kadar yükseltme kartı ağırlığı x0.1 (1.7 -> 0.17). Simülasyon (2 yuva, hep
	-- silah alan oyuncu): ilk 12 turda 2 evo %5.8 -> %0.3; 10. seviyeye kadar ilk evo ihtimali değişmez (~%49).
	EarlyEvolvedLevels = 13,
	EarlyEvolvedUpgradeMultiplier = 0.1,
	-- Pasif çeşidi sınırı yoktur; kart, kendi MaxLevel'ına ya da stat tavanına gelince havuzdan çıkar.
	WeaponMaxLevel = 5, -- evrim seviye almaz (tek seviye)
	MaxOrbs = 300,
	-- Boss gelince (ara ve ana) haritadaki tüm XP orb'ları kendiliğinden toplanır (en yakın oyuncuya).
	BossXpVacuum = true,
	-- Ana boss gelince (orb'lar toplandıktan sonra) takıma verilen bedava seviye.
	MainBossBonusLevels = 1,

	-- Toplamın 100 olması gerekmez; oranlar istemciye yüzde olarak gösterilebilir (CardRarity.Odds).
	-- Kart nadirlikleri plan F1-5'e göre Common..Legendary; Mythic kartı şimdilik çıkmaz (ağırlık 0).
	RarityWeights = { Common = 50, Uncommon = 25, Rare = 15, Epic = 7, Legendary = 3, Mythic = 0 },
	RarityBonusMultiplier = { Common = 1, Uncommon = 1.3, Rare = 1.6, Epic = 2.0, Legendary = 2.5, Mythic = 3 },
	LuckRarityScaling = 1,
}

return settings
