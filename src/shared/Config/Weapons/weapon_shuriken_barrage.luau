--!strict
-- F1-3 evrimi Shuriken Barrage: weapon_shuriken son seviyesine (5) gelince buna dönüşür.
-- Shuriken'ler Duration saniye boyunca sınırsız seker (Bounces = -1); yine de aynı mobu iki kez vurmaz.
-- MaxActive = slot sayısı: her shuriken bir slotu Duration boyunca doldurur, slot boşalmadan o slottan
-- yenisi atılmaz; ekranda en fazla MaxActive Barrage shuriken'i olur. Cooldown = Duration / MaxActive
-- olduğu için slotlar kaydırmalı atılır (4 slotta 0.75 sn arayla). Saldırı hızı statı bu sınırı delemez
-- (bkz. _ShurikenFire).
-- Evrim tek seviyedir: evrimden sonra seviye almaz, kart havuzundan çıkar (IsEvolution = true, MaxLevel = 1).
-- Denge (120 mobluk test alanında ölçülen sürü DPS'i): 20.6 hasarla ~205, 17 hasarla ~170 (orantıyla).
-- Denge notu: sınırsız sekmede bir atışın kaç mob vurduğunu asıl belirleyen ProjectileSpeed x Duration'dır
-- (mermi bu sürede ne kadar yol alırsa o kadar mob arasında seker). Sekme hasarı ortak kural: 1. sekme %70,
-- sonrakiler %50 (StatRules.Bounce*); toplamı Duration sınırlar.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_shuriken_barrage",
	DisplayNameKey = "Weapon.ShurikenBarrage.Name",
	DescriptionKey = "Weapon.ShurikenBarrage.Desc",
	ModelName = "ShurikenBarrage",
	IconAssetId = "rbxassetid://0",
	Rarity = "Common", -- kart çerçevesinin rengi (Common, Uncommon, Rare, Epic)
	IsStarter = false,
	IsEvolution = true,
	MaxLevel = 1,
	Levels = {
		{
			Damage = 21, -- tek hedefte Shuriken Sv6'nın altında kalmasın (17 -> 21)
			Cooldown = 0.75,
			Projectiles = 1,
			MaxActive = 4,
			Range = 42,
			ProjectileSpeed = 57,
			Bounces = -1,
			BounceRange = 11,
			Duration = 3,
		},
	},
}

return config
