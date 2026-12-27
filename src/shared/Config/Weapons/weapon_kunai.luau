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
	Rarity = "Common", -- kart çerçevesinin rengi (Common, Uncommon, Rare, Epic)
	IsStarter = true,
	MaxLevel = 6,
	Levels = {
		{ Damage = 9.7, Cooldown = 1.2, Projectiles = 1, Range = 40, Pierce = 1, ProjectileSpeed = 80 },
		{ Damage = 12.1, Cooldown = 1.15, Projectiles = 2, Range = 40, Pierce = 1, ProjectileSpeed = 80 },
		{ Damage = 14.5, Cooldown = 1.1, Projectiles = 2, Range = 45, Pierce = 2, ProjectileSpeed = 90 },
		{ Damage = 16.9, Cooldown = 1.05, Projectiles = 3, Range = 45, Pierce = 2, ProjectileSpeed = 90 },
		{ Damage = 20.6, Cooldown = 1.0, Projectiles = 3, Range = 50, Pierce = 2, ProjectileSpeed = 100 },
		{ Damage = 24, Cooldown = 0.95, Projectiles = 3, Range = 50, Pierce = 2, ProjectileSpeed = 100 },
	},
	EvolvesInto = "weapon_kunai_storm",
}

return config
