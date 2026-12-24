--!strict
-- F4-4 evrimi Ice Age: weapon_ice_walker 5. seviyede buna dönüşür. Buz izi Sv5 değerleriyle devam eder; ayrıca
-- VolleyInterval sn'de bir oyuncunun baktığı yöne yelpaze şeklinde Projectiles kadar buz sarkıtı fırlatır
-- (VolleyDamage hasar, Pierce mob deler, Range kadar gider).
-- Evrim tek seviyedir: evrimden sonra seviye almaz, kart havuzundan çıkar (IsEvolution = true, MaxLevel = 1).
-- Denge (Ice Walker ile aynı ölçüm): ~545; iki kat geniş iz (Ekin) ile Uncommon evo hedefinin (~290) üstünde.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_ice_age",
	DisplayNameKey = "Weapon.IceAge.Name",
	DescriptionKey = "Weapon.IceAge.Desc",
	ModelName = "IceAge",
	IconAssetId = "rbxassetid://0",
	Rarity = "Uncommon", -- kart çerçevesinin rengi (Common, Uncommon, Rare, Epic)
	IsStarter = false,
	IsEvolution = true,
	MaxLevel = 1,
	Levels = {
		{
			Damage = 8.7, -- Ekin: 6.9 -> 7.9 -> 8.7
			Cooldown = 0.3,
			Projectiles = 3,
			Range = 35,
			Area = 6, -- Ekin: iz iki kat geniş (3 -> 6)
			Duration = 2.5,
			HitInterval = 0.5,
			Slow = 0.5,
			SlowDuration = 1,
			VolleyInterval = 1.5,
			VolleyDamage = 27.2, -- Ekin: 21.5 -> 24.7 -> 27.2
			Pierce = 5,
			ProjectileSpeed = 60,
			Spread = 15,
		},
	},
}

return config
