--!strict
-- F1-4 Thunderbolt (Uncommon ayarında; Kunai/Shuriken Common): oyuncunun çevresinde (Range) rastgele bir düşmana yıldırım düşer,
-- ChainRange içindeki en yakın vurulmamış düşmanlara Chains kez zincirlenir (Seviye 1: 2 zincir,
-- her seviye +1). Her atlamada hasar ChainDamageMultiplier ile çarpılır. Kalabalıkta güçlü, tek hedefte zayıf.
-- Zincirdeki hasar düşüşü Shuriken'den yumuşaktır (0.92 / 0.85). Evrimi: weapon_storm_cloud.
-- Değerler başlangıç değeridir, dengeyi Kişi 2 ayarlar.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_thunderbolt",
	DisplayNameKey = "Weapon.Thunderbolt.Name",
	DescriptionKey = "Weapon.Thunderbolt.Desc",
	ModelName = "Thunderbolt",
	IconAssetId = "rbxassetid://0",
	Rarity = "Uncommon", -- kart çerçevesinin rengi (Common, Uncommon, Rare, Epic)
	IsStarter = false,
	MaxLevel = 5,
	-- Projectiles = bir atıştaki yıldırım sayısı.
	Levels = {
		{
			Damage = 13,
			Cooldown = 1.5,
			Projectiles = 1,
			Range = 30,
			Chains = 2,
			ChainRange = 10,
			ChainDamageMultiplier = 0.92,
		},
		{
			Damage = 15,
			Cooldown = 1.45,
			Projectiles = 1,
			Range = 30,
			Chains = 3,
			ChainRange = 10,
			ChainDamageMultiplier = 0.92,
		},
		{
			Damage = 18,
			Cooldown = 1.4,
			Projectiles = 1,
			Range = 32,
			Chains = 4,
			ChainRange = 11,
			ChainDamageMultiplier = 0.92,
		},
		{
			Damage = 20,
			Cooldown = 1.3,
			Projectiles = 1,
			Range = 32,
			Chains = 5,
			ChainRange = 11,
			ChainDamageMultiplier = 0.92,
		},
		{
			Damage = 25,
			Cooldown = 1.1,
			Projectiles = 1,
			Range = 35,
			Chains = 6,
			ChainRange = 12,
			ChainDamageMultiplier = 0.92,
		},
	},
	EvolvesInto = "weapon_storm_cloud",
}

return config
