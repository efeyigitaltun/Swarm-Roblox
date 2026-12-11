--!strict
-- F1-3 evrimi Shuriken Barrage: weapon_shuriken son seviyesine (5) gelince buna dönüşür.
-- Shuriken'ler Duration saniye boyunca sınırsız seker (Bounces = -1); yine de aynı mobu iki kez vurmaz.
-- MaxActive = slot sayısı: her shuriken bir slotu Duration boyunca doldurur, slot boşalmadan o slottan
-- yenisi atılmaz; ekranda en fazla MaxActive Barrage shuriken'i olur. Cooldown = Duration / MaxActive
-- olduğu için slotlar kaydırmalı atılır (2 slotta 1.5 sn arayla). Saldırı hızı statı bu sınırı delemez
-- (bkz. _ShurikenFire).
-- Sıra (Efe'nin #31 modeli): shuriken 5 -> evrim -> 6 ... 10. Levels[1] evrim anı, Levels[2..6] = seviye 6-10.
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
	MaxLevel = 6,
	Levels = {
		{
			Damage = 40,
			Cooldown = 3.0,
			Projectiles = 1,
			MaxActive = 1,
			Range = 40,
			ProjectileSpeed = 35,
			Bounces = -1,
			BounceRange = 10,
			BounceDamageMultiplier = 0.9,
			Duration = 3,
		},
		{
			Damage = 48,
			Cooldown = 3.0,
			Projectiles = 1,
			MaxActive = 1,
			Range = 40,
			ProjectileSpeed = 35,
			Bounces = -1,
			BounceRange = 10,
			BounceDamageMultiplier = 0.9,
			Duration = 3,
		},
		{
			Damage = 56,
			Cooldown = 3.0,
			Projectiles = 1,
			MaxActive = 1,
			Range = 42,
			ProjectileSpeed = 38,
			Bounces = -1,
			BounceRange = 11,
			BounceDamageMultiplier = 0.9,
			Duration = 3,
		},
		{
			Damage = 32,
			Cooldown = 1.5,
			Projectiles = 1,
			MaxActive = 2,
			Range = 42,
			ProjectileSpeed = 38,
			Bounces = -1,
			BounceRange = 11,
			BounceDamageMultiplier = 0.9,
			Duration = 3,
		},
		{
			Damage = 34,
			Cooldown = 1.5,
			Projectiles = 1,
			MaxActive = 2,
			Range = 45,
			ProjectileSpeed = 40,
			Bounces = -1,
			BounceRange = 12,
			BounceDamageMultiplier = 0.9,
			Duration = 3,
		},
		{
			Damage = 38,
			Cooldown = 1.5,
			Projectiles = 1,
			MaxActive = 2,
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
