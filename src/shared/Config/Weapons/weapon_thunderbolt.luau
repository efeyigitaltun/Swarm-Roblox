--!strict
-- F1-4 Thunderbolt (Common): oyuncunun çevresinde (Range) rastgele bir düşmana yıldırım düşer,
-- ChainRange içindeki en yakın vurulmamış düşmanlara Chains kez zincirlenir (Seviye 1: 2 zincir,
-- her seviye +1). Her atlamada hasar ChainDamageMultiplier ile çarpılır. Kalabalıkta güçlü, tek hedefte zayıf.
-- Vuruş başı hasar Kunai'den düşüktür (Kunai ölçüt silahtır). Evrimi: Storm Cloud (henüz yok).
-- Değerler başlangıç değeridir, dengeyi Kişi 2 ayarlar.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_thunderbolt",
	DisplayNameKey = "Weapon.Thunderbolt.Name",
	DescriptionKey = "Weapon.Thunderbolt.Desc",
	ModelName = "Thunderbolt",
	IconAssetId = "rbxassetid://0",
	IsStarter = false,
	MaxLevel = 5,
	-- Projectiles = bir atıştaki yıldırım sayısı.
	Levels = {
		{
			Damage = 5,
			Cooldown = 1.5,
			Projectiles = 1,
			Range = 30,
			Chains = 2,
			ChainRange = 10,
			ChainDamageMultiplier = 0.85,
		},
		{
			Damage = 6,
			Cooldown = 1.45,
			Projectiles = 1,
			Range = 30,
			Chains = 3,
			ChainRange = 10,
			ChainDamageMultiplier = 0.85,
		},
		{
			Damage = 7,
			Cooldown = 1.4,
			Projectiles = 1,
			Range = 32,
			Chains = 4,
			ChainRange = 11,
			ChainDamageMultiplier = 0.85,
		},
		{
			Damage = 8,
			Cooldown = 1.3,
			Projectiles = 1,
			Range = 32,
			Chains = 5,
			ChainRange = 11,
			ChainDamageMultiplier = 0.85,
		},
		{
			Damage = 10,
			Cooldown = 1.1,
			Projectiles = 1,
			Range = 35,
			Chains = 6,
			ChainRange = 12,
			ChainDamageMultiplier = 0.85,
		},
	},
	-- Evrimi (weapon_storm_cloud) davranışı Ekin onaylayınca eklenecek.
}

return config
