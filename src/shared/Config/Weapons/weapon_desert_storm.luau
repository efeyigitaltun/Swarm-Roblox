--!strict
-- F2-5 evrimi Desert Storm: weapon_sand_tornado 5. seviyede buna dönüşür. Aynı davranış; 3 dev hortum daha geniş
-- alana daha çok vurur (Ekin), mobları daha uzaktan ve hızlı çeker, %50 yavaşlatır.
-- Denge (yürüyen oyuncu, 120 mob): tahmini sürü DPS ~545. Range kullanılmaz.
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
			Damage = 22,
			Cooldown = 4,
			Projectiles = 3,
			Range = 0,
			Area = 5.5,
			Duration = 4,
			HitInterval = 0.5,
			Slow = 0.5,
			SlowDuration = 1,
			ProjectileSpeed = 9,
			ZigzagWidth = 4,
			ZigzagTime = 1.6,
			PullRadius = 10,
			PullSpeed = 7,
		},
	},
}

return config
