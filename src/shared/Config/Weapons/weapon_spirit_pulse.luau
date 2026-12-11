--!strict
-- ÖRNEK silah: oyuncunun etrafında ruh enerjisi dalgası; yarıçap içindeki tüm moblara hasar.
-- Mermi atmaz (alan silahı örneği). Değerler başlangıç değeridir, dengeyi Kişi 2 ayarlar.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_spirit_pulse",
	DisplayNameKey = "Weapon.SpiritPulse.Name",
	DescriptionKey = "Weapon.SpiritPulse.Desc",
	ModelName = "SpiritPulse",
	IconAssetId = "rbxassetid://0",
	IsStarter = true,
	MaxLevel = 10,
	-- Projectiles bu silahta kullanılmaz; Range = hedef arama mesafesi, Area = dalga yarıçapı.
	Levels = {
		{ Damage = 6, Cooldown = 2.0, Projectiles = 1, Range = 7, Area = 7 },
		{ Damage = 8, Cooldown = 1.9, Projectiles = 1, Range = 8, Area = 8 },
		{ Damage = 10, Cooldown = 1.8, Projectiles = 1, Range = 8, Area = 8 },
		{ Damage = 12, Cooldown = 1.6, Projectiles = 1, Range = 9, Area = 9 },
		{ Damage = 15, Cooldown = 1.4, Projectiles = 1, Range = 10, Area = 10 },
		{ Damage = 17, Cooldown = 1.35, Projectiles = 1, Range = 10, Area = 10 },
		{ Damage = 19, Cooldown = 1.3, Projectiles = 1, Range = 11, Area = 11 },
		{ Damage = 22, Cooldown = 1.2, Projectiles = 1, Range = 11, Area = 11 },
		{ Damage = 25, Cooldown = 1.1, Projectiles = 1, Range = 12, Area = 12 },
		{ Damage = 28, Cooldown = 1.0, Projectiles = 1, Range = 12, Area = 12 },
	},
}

return config
