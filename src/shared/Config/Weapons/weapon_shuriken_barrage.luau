--!strict
-- F1-3 evrimi Shuriken Barrage: weapon_shuriken son seviyesine (5) gelince buna dönüşür.
-- Shuriken'ler Duration saniye boyunca sınırsız seker (Bounces = -1); yine de aynı mobu iki kez vurmaz.
-- Evrimden sonra 5 seviye daha alır. IsEvolution = true olduğu için kart havuzunda çıkmaz.
-- Değerler başlangıç değeridir, dengeyi Kişi 2 ayarlar.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_shuriken_barrage",
	DisplayNameKey = "Weapon.ShurikenBarrage.Name",
	DescriptionKey = "Weapon.ShurikenBarrage.Desc",
	ModelName = "ShurikenBarrage",
	IconAssetId = "rbxassetid://0",
	IsStarter = false,
	IsEvolution = true,
	MaxLevel = 5,
	Levels = {
		{
			Damage = 14,
			Cooldown = 2.0,
			Projectiles = 1,
			Range = 40,
			ProjectileSpeed = 85,
			Bounces = -1,
			BounceRange = 15,
			Duration = 3,
		},
		{
			Damage = 16,
			Cooldown = 1.9,
			Projectiles = 1,
			Range = 40,
			ProjectileSpeed = 85,
			Bounces = -1,
			BounceRange = 15,
			Duration = 3,
		},
		{
			Damage = 18,
			Cooldown = 1.8,
			Projectiles = 2,
			Range = 42,
			ProjectileSpeed = 90,
			Bounces = -1,
			BounceRange = 16,
			Duration = 3,
		},
		{
			Damage = 21,
			Cooldown = 1.7,
			Projectiles = 2,
			Range = 42,
			ProjectileSpeed = 90,
			Bounces = -1,
			BounceRange = 16,
			Duration = 3,
		},
		{
			Damage = 24,
			Cooldown = 1.6,
			Projectiles = 3,
			Range = 45,
			ProjectileSpeed = 95,
			Bounces = -1,
			BounceRange = 17,
			Duration = 3,
		},
	},
}

return config
