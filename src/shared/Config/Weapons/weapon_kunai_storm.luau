--!strict
-- ÖRNEK evrim: weapon_kunai son seviyesine (5) gelince buna dönüşür. Sıra: kunai 4 -> 5 -> evrim -> 6 ... 10.
-- Levels[1] evrim anının değerleri; Levels[2..6] kartlarda kunai'nin devamı olarak 6-10. seviye görünür.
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
	MaxLevel = 6,
	Levels = {
		{ Damage = 20, Cooldown = 0.5, Projectiles = 8, Range = 50, Pierce = 4, ProjectileSpeed = 110 }, -- evrim
		{ Damage = 22, Cooldown = 0.48, Projectiles = 8, Range = 52, Pierce = 4, ProjectileSpeed = 110 }, -- 6
		{ Damage = 25, Cooldown = 0.46, Projectiles = 9, Range = 54, Pierce = 5, ProjectileSpeed = 115 }, -- 7
		{ Damage = 28, Cooldown = 0.44, Projectiles = 9, Range = 56, Pierce = 5, ProjectileSpeed = 115 }, -- 8
		{ Damage = 31, Cooldown = 0.42, Projectiles = 10, Range = 58, Pierce = 6, ProjectileSpeed = 120 }, -- 9
		{ Damage = 34, Cooldown = 0.4, Projectiles = 10, Range = 60, Pierce = 6, ProjectileSpeed = 120 }, -- 10
	},
}

return config
