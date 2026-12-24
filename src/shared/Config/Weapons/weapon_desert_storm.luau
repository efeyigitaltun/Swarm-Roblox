--!strict
-- F2-5 evrimi Desert Storm: weapon_sand_tornado 5. seviyede buna dönüşür. 3 büyük hortum hiç kaybolmadan
-- oyuncunun çevresinde döner, değdiği mobu vurur ve %50 yavaşlatır.
-- Denge hedefi: Uncommon evo ~290. Cooldown kullanılmaz (Permanent), Range kullanılmaz.
-- Evrim tek seviyedir: evrimden sonra seviye almaz, kart havuzundan çıkar (IsEvolution = true, MaxLevel = 1).
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_desert_storm",
	DisplayNameKey = "Weapon.DesertStorm.Name",
	DescriptionKey = "Weapon.DesertStorm.Desc",
	ModelName = "DesertStorm",
	IconAssetId = "rbxassetid://0",
	Rarity = "Uncommon", -- kart çerçevesinin rengi (Common, Uncommon, Rare, Epic)
	IsStarter = false,
	IsEvolution = true,
	MaxLevel = 1,
	Levels = {
		{
			Damage = 20, -- Ekin: 11.3 -> 20
			Cooldown = 0.1,
			Projectiles = 3,
			Range = 0,
			Area = 4,
			HitInterval = 0.5,
			Slow = 0.5,
			SlowDuration = 1,
			OrbitRadius = 8,
			OrbitSpeed = 0.4,
			Permanent = true,
		},
	},
}

return config
