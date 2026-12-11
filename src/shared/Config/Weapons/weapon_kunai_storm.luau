--!strict
-- ÖRNEK evrim: weapon_kunai son seviyesine (5) gelince buna dönüşür. Evrimden sonra 5 seviye daha
-- yükseltilebilir; kartlarda kunai'nin devamı olarak 6-10. seviye diye görünür.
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
	MaxLevel = 5,
	Levels = {
		{ Damage = 20, Cooldown = 0.5, Projectiles = 8, Range = 50, Pierce = 4, ProjectileSpeed = 110 },
		{ Damage = 23, Cooldown = 0.48, Projectiles = 8, Range = 52, Pierce = 4, ProjectileSpeed = 110 },
		{ Damage = 26, Cooldown = 0.45, Projectiles = 9, Range = 54, Pierce = 5, ProjectileSpeed = 115 },
		{ Damage = 30, Cooldown = 0.42, Projectiles = 9, Range = 56, Pierce = 5, ProjectileSpeed = 115 },
		{ Damage = 34, Cooldown = 0.4, Projectiles = 10, Range = 60, Pierce = 6, ProjectileSpeed = 120 },
	},
}

return config
