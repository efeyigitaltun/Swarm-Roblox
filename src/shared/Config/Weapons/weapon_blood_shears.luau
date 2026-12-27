--!strict
-- Grand Shears evrimi Blood Shears (Ekin): aynı iki kesiş, kesilen düşman DotDuration sn kanar (saniyede DotPerSecond;
-- üst üste binmez, süresi yenilenir). Evrim tek seviyedir (IsEvolution = true, MaxLevel = 1).
-- Denge (hesap: 31 stud yarıçapta 120 mob, bonussuz sürü DPS): ~500, kanama dahil (Moon Slash ~170).
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_blood_shears",
	DisplayNameKey = "Weapon.BloodShears.Name",
	DescriptionKey = "Weapon.BloodShears.Desc",
	ModelName = "BloodShears",
	IconAssetId = "rbxassetid://0",
	Rarity = "Common",
	IsStarter = false,
	IsEvolution = true,
	MaxLevel = 1,
	Levels = {
		{
			Damage = 36,
			Cooldown = 1.3,
			Projectiles = 1,
			Range = 11.25,
			Angle = 180,
			Delay = 0.25,
			DotPerSecond = 10,
			DotDuration = 3,
		},
	},
}

return config
