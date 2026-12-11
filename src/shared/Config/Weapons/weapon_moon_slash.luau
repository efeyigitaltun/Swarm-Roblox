--!strict
-- F1-2 evrimi Moon Slash: weapon_katana son seviyesine (5) gelince buna dönüşür.
-- 360° dönüş vuruşu: etrafındaki her yöndeki moblara hasar.
-- Evrim tek seviyedir: evrimden sonra seviye almaz, kart havuzundan çıkar (IsEvolution = true, MaxLevel = 1).
-- Denge (120 mobluk test alanında ölçülen sürü DPS'i): ~192. Common evo hedefi ~190-200.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_moon_slash",
	DisplayNameKey = "Weapon.MoonSlash.Name",
	DescriptionKey = "Weapon.MoonSlash.Desc",
	ModelName = "MoonSlash",
	IconAssetId = "rbxassetid://0",
	IsStarter = false,
	IsEvolution = true,
	MaxLevel = 1,
	Levels = {
		{ Damage = 36, Cooldown = 0.95, Projectiles = 1, Range = 8.5, Angle = 360 },
	},
}

return config
