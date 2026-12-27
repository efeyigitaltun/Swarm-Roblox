--!strict
-- Grand Shears (Common, Ekin): oyuncunun önündeki 180 dereceyi, Delay sn sonra arkasındaki 180 dereceyi keser.
-- Range = yarıçap (Area statı büyütür). Projectiles kullanılmaz. Evrimi: weapon_blood_shears.
-- Denge (hesap: 31 stud yarıçapta 120 mob, bonussuz sürü DPS): Sv1 ~20-30, Sv5 ~80-110 (Katana ~22 / ~75).
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_grand_shears",
	DisplayNameKey = "Weapon.GrandShears.Name",
	DescriptionKey = "Weapon.GrandShears.Desc",
	ModelName = "GrandShears",
	IconAssetId = "rbxassetid://0",
	Rarity = "Common",
	IsStarter = false,
	MaxLevel = 5,
	Levels = {
		{ Damage = 13, Cooldown = 1.8, Projectiles = 1, Range = 6.3, Angle = 180, Delay = 0.3 },
		{ Damage = 16, Cooldown = 1.75, Projectiles = 1, Range = 6.3, Angle = 180, Delay = 0.3 },
		{ Damage = 20, Cooldown = 1.7, Projectiles = 1, Range = 6.6, Angle = 180, Delay = 0.3 },
		{ Damage = 25, Cooldown = 1.6, Projectiles = 1, Range = 6.8, Angle = 180, Delay = 0.3 },
		{ Damage = 30, Cooldown = 1.5, Projectiles = 1, Range = 7, Angle = 180, Delay = 0.3 },
	},
	EvolvesInto = "weapon_blood_shears",
}

return config
