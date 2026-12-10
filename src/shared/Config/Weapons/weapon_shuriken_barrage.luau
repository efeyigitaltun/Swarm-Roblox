--!strict
-- F1-3 evrimi Shuriken Barrage: weapon_shuriken son seviyesine (5) gelince buna dönüşür.
-- Shuriken'ler Duration saniye boyunca sınırsız seker (Bounces = -1); yine de aynı mobu iki kez vurmaz.
-- Evrimden sonra 5 seviye daha alır. IsEvolution = true olduğu için kart havuzunda çıkmaz.
-- Değerler başlangıç değeridir, dengeyi Kişi 2 ayarlar.
-- Denge notu: sınırsız sekmede bir atışın kaç mob vurduğunu asıl belirleyen ProjectileSpeed x Duration'dır
-- (mermi bu sürede ne kadar yol alırsa o kadar mob arasında seker). Güç düşürmek için önce hızı düşürün.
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
			Damage = 8,
			Cooldown = 3.0,
			Projectiles = 1,
			Range = 40,
			ProjectileSpeed = 35,
			Bounces = -1,
			BounceRange = 10,
			Duration = 3,
		},
		{
			Damage = 9,
			Cooldown = 2.85,
			Projectiles = 1,
			Range = 40,
			ProjectileSpeed = 35,
			Bounces = -1,
			BounceRange = 10,
			Duration = 3,
		},
		{
			Damage = 10,
			Cooldown = 2.7,
			Projectiles = 1,
			Range = 42,
			ProjectileSpeed = 38,
			Bounces = -1,
			BounceRange = 11,
			Duration = 3,
		},
		{
			Damage = 12,
			Cooldown = 2.55,
			Projectiles = 1,
			Range = 42,
			ProjectileSpeed = 38,
			Bounces = -1,
			BounceRange = 11,
			Duration = 3,
		},
		{
			Damage = 14,
			Cooldown = 2.4,
			Projectiles = 2,
			Range = 45,
			ProjectileSpeed = 40,
			Bounces = -1,
			BounceRange = 12,
			Duration = 3,
		},
	},
}

return config
