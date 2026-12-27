--!strict
-- F1-4 Thunderbolt (Uncommon ayarında; Kunai/Shuriken Common): oyuncunun çevresinde (Range) rastgele bir düşmana yıldırım düşer,
-- ChainRange içindeki en yakın vurulmamış düşmanlara Chains kez zincirlenir (Seviye 1: 2 zincir,
-- her seviye +1). Zincir hasarı seken silahların ortak kuralıyla: 1. atlama %70, sonrakiler %50
-- (StatRules.Bounce*). Kalabalıkta güçlü, tek hedefte zayıf. Evrimi: weapon_storm_cloud.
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
	MaxLevel = 6,
	-- Projectiles = bir atıştaki yıldırım sayısı.
	Levels = {
		{
			Damage = 16.4,
			Cooldown = 1.5,
			Projectiles = 1,
			Range = 30,
			Chains = 2,
			ChainRange = 10,
		},
		{
			Damage = 18.9,
			Cooldown = 1.45,
			Projectiles = 1,
			Range = 30,
			Chains = 3,
			ChainRange = 10,
		},
		{
			Damage = 22.8,
			Cooldown = 1.4,
			Projectiles = 1,
			Range = 32,
			Chains = 4,
			ChainRange = 11,
		},
		{
			Damage = 25.3,
			Cooldown = 1.3,
			Projectiles = 1,
			Range = 32,
			Chains = 5,
			ChainRange = 11,
		},
		{
			Damage = 31.6,
			Cooldown = 1.1,
			Projectiles = 1,
			Range = 35,
			Chains = 6,
			ChainRange = 12,
		},
		{
			Damage = 36,
			Cooldown = 1.05,
			Projectiles = 1,
			Range = 35,
			Chains = 7,
			ChainRange = 12,
		},
	},
	EvolvesInto = "weapon_storm_cloud",
}

return config
