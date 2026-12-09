--!strict
-- ÖRNEK evrim: weapon_kunai max seviye + passive_swift_feet ile buna dönüşür.
-- IsEvolution = true olduğu için kart havuzunda çıkmaz.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_kunai_storm",
	DisplayNameKey = "Weapon.KunaiStorm.Name",
	DescriptionKey = "Weapon.KunaiStorm.Desc",
	ModelName = "KunaiStorm",
	IconAssetId = "rbxassetid://0",
	IsStarter = false,
	IsEvolution = true,
	MaxLevel = 1,
	Levels = {
		{ Damage = 20, Cooldown = 0.5, Projectiles = 8, Range = 50, Pierce = 4, ProjectileSpeed = 110 },
	},
}

return config
