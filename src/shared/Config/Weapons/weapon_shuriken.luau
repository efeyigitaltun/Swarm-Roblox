--!strict
-- F1-3 Shuriken (Common): en yakın düşmana shuriken fırlatır; çarpınca menzildeki en yakın vurulmamış
-- düşmana seker. Seviye 1'de 2 düşman vurur (1 sekme), her seviye +1 sekme. Aynı mobu iki kez vurmaz.
-- Her sekmede hasar BounceDamageMultiplier ile çarpılır. Vuruş başı hasar Kunai'den düşüktür
-- (Kunai ölçüt silahtır); Shuriken'in avantajı birden çok düşmana yayılmasıdır.
-- Evrimi: weapon_shuriken_barrage. Değerler başlangıç değeridir, dengeyi Kişi 2 ayarlar.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_shuriken",
	DisplayNameKey = "Weapon.Shuriken.Name",
	DescriptionKey = "Weapon.Shuriken.Desc",
	ModelName = "Shuriken",
	IconAssetId = "rbxassetid://0",
	IsStarter = true,
	MaxLevel = 5,
	-- Range = ilk atış menzili, BounceRange = sekme hedefi arama yarıçapı, Bounces = sekme sayısı.
	Levels = {
		{
			Damage = 6,
			Cooldown = 1.3,
			Projectiles = 1,
			Range = 35,
			ProjectileSpeed = 70,
			Bounces = 1,
			BounceRange = 12,
			BounceDamageMultiplier = 0.85,
		},
		{
			Damage = 7,
			Cooldown = 1.25,
			Projectiles = 1,
			Range = 35,
			ProjectileSpeed = 70,
			Bounces = 2,
			BounceRange = 12,
			BounceDamageMultiplier = 0.85,
		},
		{
			Damage = 9,
			Cooldown = 1.2,
			Projectiles = 1,
			Range = 38,
			ProjectileSpeed = 75,
			Bounces = 3,
			BounceRange = 13,
			BounceDamageMultiplier = 0.85,
		},
		{
			Damage = 10,
			Cooldown = 1.1,
			Projectiles = 1,
			Range = 38,
			ProjectileSpeed = 75,
			Bounces = 4,
			BounceRange = 13,
			BounceDamageMultiplier = 0.85,
		},
		{
			Damage = 12,
			Cooldown = 1.0,
			Projectiles = 1,
			Range = 40,
			ProjectileSpeed = 80,
			Bounces = 5,
			BounceRange = 14,
			BounceDamageMultiplier = 0.85,
		},
	},
	EvolvesInto = "weapon_shuriken_barrage",
}

return config
