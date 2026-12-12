--!strict
-- F1-2 evrimi Moon Slash: weapon_katana son seviyesine (5) gelince buna dönüşür.
-- 360° dönüş vuruşu: etrafındaki her yöndeki moblara hasar.
-- Evrim tek seviyedir: evrimden sonra seviye almaz, kart havuzundan çıkar (IsEvolution = true, MaxLevel = 1).
-- Denge (300 rastgele dizilim ortalaması): 120 mob ~354, 60 mob ~172, 30 mob ~84, tek hedef 45 DPS.
-- Sonuç yakındaki mob sayısına çok bağlıdır; yakın dövüş riski için kalabalıkta diğer Common evolardan güçlüdür.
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
		{ Damage = 43, Cooldown = 0.95, Projectiles = 1, Range = 7, Angle = 360 },
	},
}

return config
