--!strict
-- F1-3 Shuriken (Common): en yakın düşmana shuriken fırlatır; çarpınca menzildeki en yakın vurulmamış
-- düşmana seker. Seviye 1'de 2 düşman vurur (1 sekme), her seviye +1 sekme. Aynı mobu iki kez vurmaz.
-- Sekme hasarı bütün seken silahlarda ortak: 1. sekme %70, sonrakiler %50 (StatRules.Bounce*). Vuruş başı hasar Kunai'den düşüktür
-- (Kunai ölçüt silahtır); Shuriken'in avantajı birden çok düşmana yayılmasıdır.
-- Denge (120 mobluk test alanında ölçülen sürü DPS'i, Sv1-5): ~11, 23, 39, 63, 93 (Kunai Sv5 ~102).
-- Evrimi: weapon_shuriken_barrage. Değerler başlangıç değeridir, dengeyi Kişi 2 ayarlar.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_shuriken",
	DisplayNameKey = "Weapon.Shuriken.Name",
	DescriptionKey = "Weapon.Shuriken.Desc",
	ModelName = "Shuriken",
	IconAssetId = "rbxassetid://0",
	Rarity = "Common", -- kart çerçevesinin rengi (Common, Uncommon, Rare, Epic)
	IsStarter = true,
	MaxLevel = 6,
	-- Range = ilk atış menzili, BounceRange = sekme hedefi arama yarıçapı, Bounces = sekme sayısı.
	Levels = {
		{
			Damage = 8.5,
			Cooldown = 1.2,
			Projectiles = 1,
			Range = 35,
			ProjectileSpeed = 105,
			Bounces = 1,
			BounceRange = 12,
		},
		{
			Damage = 10.9,
			Cooldown = 1.1,
			Projectiles = 1,
			Range = 35,
			ProjectileSpeed = 105,
			Bounces = 2,
			BounceRange = 12,
		},
		{
			Damage = 13.3,
			Cooldown = 1.0,
			Projectiles = 1,
			Range = 38,
			ProjectileSpeed = 112,
			Bounces = 3,
			BounceRange = 13,
		},
		{
			Damage = 15.7,
			Cooldown = 0.9,
			Projectiles = 1,
			Range = 38,
			ProjectileSpeed = 112,
			Bounces = 4,
			BounceRange = 13,
		},
		{
			Damage = 18.2,
			Cooldown = 0.8,
			Projectiles = 1,
			Range = 40,
			ProjectileSpeed = 120,
			Bounces = 5,
			BounceRange = 14,
		},
		{
			Damage = 20.6,
			Cooldown = 0.75,
			Projectiles = 1,
			Range = 40,
			ProjectileSpeed = 120,
			Bounces = 6,
			BounceRange = 14,
		},
	},
	EvolvesInto = "weapon_shuriken_barrage",
}

return config
