--!strict
-- F1-2 evrimi Moon Slash: weapon_katana son seviyesine (5) gelince buna dönüşür.
-- Sıra (Efe'nin #31 modeli): katana 5 -> evrim -> 6 ... 10. Levels[1] evrim anı, Levels[2..6] = seviye 6-10.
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
	MaxLevel = 6,
	Levels = {
		{ Damage = 26, Cooldown = 1.1, Projectiles = 1, Range = 8, Angle = 360 }, -- evrim
		{ Damage = 29, Cooldown = 1.05, Projectiles = 1, Range = 8, Angle = 360 },
		{ Damage = 33, Cooldown = 1.0, Projectiles = 1, Range = 8, Angle = 360 },
		{ Damage = 36, Cooldown = 0.95, Projectiles = 1, Range = 8.5, Angle = 360 },
		{ Damage = 38, Cooldown = 0.9, Projectiles = 1, Range = 8.5, Angle = 360 },
		{ Damage = 40, Cooldown = 0.85, Projectiles = 1, Range = 8.5, Angle = 360 }, -- 10
	},
}

return config
