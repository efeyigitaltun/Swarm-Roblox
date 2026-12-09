--!strict
-- ÖRNEK silah: en yakın moba doğru kunai fırlatır. Seviye arttıkça sayı ve delme artar.
-- Değerler başlangıç değeridir, dengeyi Kişi 2 ayarlar.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_kunai",
	DisplayNameKey = "Weapon.Kunai.Name",
	DescriptionKey = "Weapon.Kunai.Desc",
	ModelName = "Kunai",
	IconAssetId = "rbxassetid://0",
	IsStarter = true,
	MaxLevel = 5,
	Levels = {
		{ Damage = 8, Cooldown = 1.2, Projectiles = 1, Range = 40, Pierce = 1, ProjectileSpeed = 80 },
		{ Damage = 10, Cooldown = 1.1, Projectiles = 2, Range = 40, Pierce = 1, ProjectileSpeed = 80 },
		{ Damage = 12, Cooldown = 1.0, Projectiles = 2, Range = 45, Pierce = 2, ProjectileSpeed = 90 },
		{ Damage = 14, Cooldown = 0.9, Projectiles = 3, Range = 45, Pierce = 2, ProjectileSpeed = 90 },
		{ Damage = 17, Cooldown = 0.8, Projectiles = 3, Range = 50, Pierce = 3, ProjectileSpeed = 100 },
	},
	EvolvesWith = "passive_swift_feet",
	EvolvesInto = "weapon_kunai_storm",
}

return config
