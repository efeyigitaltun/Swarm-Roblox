--!strict
-- F1-3 Shuriken (Common): en yakın düşmana shuriken fırlatır; çarpınca menzildeki en yakın vurulmamış
-- düşmana seker. Seviye 1'de 2 düşman vurur (1 sekme), her seviye +1 sekme. Aynı mobu iki kez vurmaz.
-- Her sekmede hasar BounceDamageMultiplier ile çarpılır. Vuruş başı hasar Kunai'den düşüktür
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
	MaxLevel = 5,
	-- Range = ilk atış menzili, BounceRange = sekme hedefi arama yarıçapı, Bounces = sekme sayısı.
	Levels = {
		{
			Damage = 7,
			Cooldown = 1.2,
			Projectiles = 1,
			Range = 35,
			ProjectileSpeed = 105,
			Bounces = 1,
			BounceRange = 12,
			BounceDamageMultiplier = 0.92,
		},
		{
			Damage = 9,
			Cooldown = 1.1,
			Projectiles = 1,
			Range = 35,
			ProjectileSpeed = 105,
			Bounces = 2,
			BounceRange = 12,
			BounceDamageMultiplier = 0.92,
		},
		{
			Damage = 11,
			Cooldown = 1.0,
			Projectiles = 1,
			Range = 38,
			ProjectileSpeed = 112,
			Bounces = 3,
			BounceRange = 13,
			BounceDamageMultiplier = 0.92,
		},
		{
			Damage = 13,
			Cooldown = 0.9,
			Projectiles = 1,
			Range = 38,
			ProjectileSpeed = 112,
			Bounces = 4,
			BounceRange = 13,
			BounceDamageMultiplier = 0.92,
		},
		{
			Damage = 15,
			Cooldown = 0.8,
			Projectiles = 1,
			Range = 40,
			ProjectileSpeed = 120,
			Bounces = 5,
			BounceRange = 14,
			BounceDamageMultiplier = 0.92,
		},
	},
	EvolvesInto = "weapon_shuriken_barrage",
}

return config
