--!strict
-- Spear of Heaven evrimi Last Chance (Ekin): aynı dönüş; bu silahın öldürdüğü her düşman yarıçapı KillRadius stud büyütür,
-- en fazla KillRadiusMax (500 öldürme), run boyunca kalır. Evrim tek seviyedir (IsEvolution = true, MaxLevel = 1).
-- Denge (hesap: 31 stud yarıçapta 120 mob, bonussuz sürü DPS): başta ~200, öldürdükçe ~400'e çıkar (Desert Storm ~470).
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_last_chance",
	DisplayNameKey = "Weapon.LastChance.Name",
	DescriptionKey = "Weapon.LastChance.Desc",
	ModelName = "LastChance",
	IconAssetId = "rbxassetid://0",
	Rarity = "Uncommon",
	IsStarter = false,
	IsEvolution = true,
	MaxLevel = 1,
	Levels = {
		{
			Damage = 26,
			Cooldown = 0.1,
			Projectiles = 1,
			Range = 7.5,
			OrbitSpeed = 1.4,
			KillRadius = 0.008,
			KillRadiusMax = 4,
		},
	},
}

return config
