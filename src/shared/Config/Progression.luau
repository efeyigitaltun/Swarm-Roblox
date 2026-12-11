--!strict
-- Run içi ilerleme: takım XP'si, seviye atlama, kart seçimi ve kart nadirliği.
-- Değerler başlangıç değeridir, dengeyi Kişi 2 ayarlar.
local Types = require(script.Parent.Parent.Types)

local settings: Types.ProgressionSettings = {
	-- Gereken XP = (XpBase + XpPerLevel * (seviye - 1)) * (1 + XpScalePerExtraPlayer * (oyuncu - 1))
	XpBase = 5,
	XpPerLevel = 8,
	XpScalePerExtraPlayer = 0.5,

	PickTimeout = 20,
	CardOptions = 3,
	MaxWeapons = 6,
	WeaponMaxLevel = 10,
	MaxPassives = 6,
	MaxOrbs = 300,

	-- Toplamın 100 olması gerekmez; oranlar istemciye yüzde olarak gösterilebilir (CardRarity.Odds).
	RarityWeights = { Common = 60, Rare = 25, Epic = 10, Legendary = 4, Mythic = 1 },
	RarityBonusMultiplier = { Common = 1, Rare = 1.25, Epic = 1.5, Legendary = 2, Mythic = 3 },
	LuckRarityScaling = 1,
}

return settings
