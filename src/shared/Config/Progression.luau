--!strict
-- Run içi ilerleme: takım XP'si, seviye atlama, kart seçimi ve kart nadirliği.
-- Değerler başlangıç değeridir, dengeyi Kişi 2 ayarlar.
local Types = require(script.Parent.Parent.Types)

local settings: Types.ProgressionSettings = {
	-- Gereken XP = (XpBase + XpPerLevel * (seviye - 1)) * (1 + XpScalePerExtraPlayer * (oyuncu - 1))
	-- Hedef: 10 dk'lık run'da ~48 kart. Bir silahı evrimleştirmek 7 kart (alma, 5 yükseltme, evrim), evrim
	-- sonrası seviye yok; 6 evo = 41 kart (ilk silah hazır gelir). Evo sayısı sınırsızdır, 6 evo yapan az pasif alır.
	XpBase = 5,
	XpPerLevel = 7.5,
	XpScalePerExtraPlayer = 0.5,

	PickTimeout = 20,
	CardOptions = 3,
	-- Evrim seçilince oyuncunun ekranında oynayan sahne kadar run durur (oyuncu tıklayıp atlayabilir).
	EvolveSceneTime = 3.1,
	-- Kart çekiliş ağırlıkları: pasif kart 1'dir. Garanti değildir.
	-- Evrim kartı ağırlıktan bağımsızdır (hazır olunca her zaman teklif edilir).
	NewWeaponWeight = 1.7,
	-- Erken dönem dışındaki yükseltme ağırlığı. Hedef (10 dk'lık run, ~48 kart, 6 yuva, 10 silah, 20 pasif):
	-- ortalama oyuncu (silah/pasif yarı yarıya) run sonunda ~3-4 evo; az pasif alan 6 evoya ulaşabilir (~%90).
	UpgradeWeaponWeight = 4,
	EarlyUpgradeWeaponWeight = 1.7,
	MaxWeapons = 6,
	-- İlk 4 seviyede her kart teklifinde en az 1 silah kartı garanti (yoksa son kart silah kartıyla değişir).
	EarlyWeaponGuaranteeLevels = 4,
	-- İlk evo: ilk 10 turda (11. seviyeye kadar) silahına odaklanan oyuncu %50-60 ihtimalle ilk evosunu açar;
	-- yuva ve havuzdan bağımsız. Öncü silahın yükseltme kartı her teklifte yuvaya göre bu ihtimalle gelir
	-- (indeks = yuva sayısı). Simülasyon: 2 yuva/4 silah ~%59, 6 yuva/4 silah ~%60, 6/10 ~%54, 6/28 ~%51.
	-- Bu oranlar silahlar 5 seviyeyken ölçüldü; 6 seviyeyle (Ekin) ilk evo bir yükseltme daha geç gelir.
	FirstEvoLevels = 11,
	FirstEvoUpgradeChance = { 0.33, 0.33, 0.37, 0.38, 0.385, 0.385 },
	-- İlk 12 turda en fazla 1 evo hedefi (sert sınır yok): ilk evo'dan sonra 13. seviyeye kadar yükseltme
	-- ağırlığı EarlyUpgradeWeaponWeight x 0.1. İlk 12 turda 2 evo ihtimali ~%0.5'in altında.
	EarlyEvolvedLevels = 13,
	EarlyEvolvedUpgradeMultiplier = 0.1,
	-- Pasif çeşidi sınırı yoktur; kart, kendi MaxLevel'ına ya da stat tavanına gelince havuzdan çıkar.
	WeaponMaxLevel = 6, -- Ekin: 5 -> 6; evrim seviye almaz (tek seviye)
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
