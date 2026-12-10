--!strict
-- F1-2 evrimi Ay Kesiği: weapon_arc_blade son seviyesine (5) gelince buna dönüşür.
-- 360° dönüş vuruşu: etrafındaki her yöndeki moblara hasar. Evrimden sonra 5 seviye daha alır.
-- IsEvolution = true olduğu için kart havuzunda çıkmaz. Değerler başlangıç değeridir, dengeyi Kişi 2 ayarlar.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_moon_slash",
	DisplayNameKey = "Weapon.MoonSlash.Name",
	DescriptionKey = "Weapon.MoonSlash.Desc",
	ModelName = "MoonSlash",
	IconAssetId = "rbxassetid://0",
	IsStarter = false,
	IsEvolution = true,
	MaxLevel = 5,
	Levels = {
		{ Damage = 28, Cooldown = 1.0, Projectiles = 1, Range = 12, Angle = 360 },
		{ Damage = 32, Cooldown = 0.95, Projectiles = 1, Range = 13, Angle = 360 },
		{ Damage = 37, Cooldown = 0.9, Projectiles = 1, Range = 14, Angle = 360 },
		{ Damage = 42, Cooldown = 0.85, Projectiles = 1, Range = 15, Angle = 360 },
		{ Damage = 48, Cooldown = 0.8, Projectiles = 1, Range = 16, Angle = 360 },
	},
}

return config
