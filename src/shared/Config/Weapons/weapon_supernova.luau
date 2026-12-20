--!strict
-- F4-4 evrimi Supernova: weapon_bloodshot 5. seviyede buna dönüşür. Cooldown sn'de bir, Range içindeki rastgele
-- Projectiles kadar düşmanın yanında kandan yıldız şeklinde top çıkar; toplar Delay sn sonra patlar ve Area
-- yarıçapında Damage alan hasarı verir. Patlamanın vurduğu her mob Bloodshot gibi can çalar.
-- Ekin: Bloodshot'ın normal saldırısı evoda da sürer (Burst*: Bloodshot Sv5 serisi); yıldız 0,4 sn'de patlar.
-- Evrim tek seviyedir: evrimden sonra seviye almaz, kart havuzundan çıkar (IsEvolution = true, MaxLevel = 1).
-- Denge (tahmini sürü DPS): seri ~175 + yıldız ~265 = ~440 (önceki yalnız yıldız ~385).
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_supernova",
	DisplayNameKey = "Weapon.Supernova.Name",
	DescriptionKey = "Weapon.Supernova.Desc",
	ModelName = "Supernova",
	IconAssetId = "rbxassetid://0",
	Rarity = "Rare", -- kart çerçevesinin rengi (Common, Uncommon, Rare, Epic)
	IsStarter = false,
	IsEvolution = true,
	MaxLevel = 1,
	Levels = {
		{
			Damage = 45, -- yıldız patlaması (Ekin: 60.7 -> 45, seri atış eklendiği için)
			Cooldown = 1.5,
			Projectiles = 3,
			Range = 25,
			Area = 4,
			Delay = 0.4, -- Ekin: patlama daha hızlı (0.8 -> 0.4)
			-- Bloodshot Sv5 serisi
			BurstDamage = 16.5,
			BurstCount = 7,
			BurstCooldown = 1.2,
			BurstRange = 35,
			Pierce = 3,
			ProjectileSpeed = 90,
			BurstInterval = 0.08,
			LifeSteal = 0.5,
			LifeStealPerSecond = 4,
		},
	},
}

return config
