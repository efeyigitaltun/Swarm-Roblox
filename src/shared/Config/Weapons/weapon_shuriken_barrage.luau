--!strict
-- F1-3 evrimi Shuriken Barrage: weapon_shuriken son seviyesine (5) gelince buna dönüşür.
-- Shuriken'ler Duration saniye boyunca sınırsız seker (Bounces = -1); yine de aynı mobu iki kez vurmaz.
-- Bir shuriken sekerken (Duration) yenisi atılmaz; o bitince sıradaki gelir. Bu yüzden Cooldown =
-- Duration ve Projectiles = 1 (saldırı hızı statı da bu kuralı delemez, bkz. _ShurikenFire).
-- Evrimden sonra 5 seviye daha alır. IsEvolution = true olduğu için kart havuzunda çıkmaz.
-- Değerler başlangıç değeridir, dengeyi Kişi 2 ayarlar.
-- Denge notu: sınırsız sekmede bir atışın kaç mob vurduğunu asıl belirleyen ProjectileSpeed x Duration'dır
-- (mermi bu sürede ne kadar yol alırsa o kadar mob arasında seker). Her sekmede hasar
-- BounceDamageMultiplier ile azaldığı için bir atışın toplam hasarı en fazla Damage / (1 - çarpan) olur
-- (0.9 ile 10 x Damage); sınırsız sekme bu yüzden kırık olmaz.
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
			Damage = 10,
			Cooldown = 3.0,
			Projectiles = 1,
			Range = 40,
			ProjectileSpeed = 35,
			Bounces = -1,
			BounceRange = 10,
			BounceDamageMultiplier = 0.9,
			Duration = 3,
		},
		{
			Damage = 12,
			Cooldown = 3.0,
			Projectiles = 1,
			Range = 40,
			ProjectileSpeed = 35,
			Bounces = -1,
			BounceRange = 10,
			BounceDamageMultiplier = 0.9,
			Duration = 3,
		},
		{
			Damage = 14,
			Cooldown = 3.0,
			Projectiles = 1,
			Range = 42,
			ProjectileSpeed = 38,
			Bounces = -1,
			BounceRange = 11,
			BounceDamageMultiplier = 0.9,
			Duration = 3,
		},
		{
			Damage = 16,
			Cooldown = 3.0,
			Projectiles = 1,
			Range = 42,
			ProjectileSpeed = 38,
			Bounces = -1,
			BounceRange = 11,
			BounceDamageMultiplier = 0.9,
			Duration = 3,
		},
		{
			Damage = 19,
			Cooldown = 3.0,
			Projectiles = 1,
			Range = 45,
			ProjectileSpeed = 40,
			Bounces = -1,
			BounceRange = 12,
			BounceDamageMultiplier = 0.9,
			Duration = 3,
		},
	},
}

return config
