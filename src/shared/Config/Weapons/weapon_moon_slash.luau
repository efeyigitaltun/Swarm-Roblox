--!strict
-- F1-2 evrimi Moon Slash: weapon_katana son seviyesine (6) gelince buna dönüşür.
-- 360° dönüş vuruşu: etrafındaki her yöndeki moblara hasar.
-- Evrim tek seviyedir: evrimden sonra seviye almaz, kart havuzundan çıkar (IsEvolution = true, MaxLevel = 1).
-- Denge (ölçüm): kalabalıkta ~460, tek hedef 52 DPS. Range, Katana'nın son seviyesinden (8.8) biraz uzundur.
-- Sonuç yakındaki mob sayısına çok bağlıdır; yakın dövüş riski için kalabalıkta diğer Common evolardan güçlüdür.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_moon_slash",
	DisplayNameKey = "Weapon.MoonSlash.Name",
	DescriptionKey = "Weapon.MoonSlash.Desc",
	ModelName = "MoonSlash",
	IconAssetId = "rbxassetid://0",
	Rarity = "Common", -- kart çerçevesinin rengi (Common, Uncommon, Rare, Epic)
	IsStarter = false,
	IsEvolution = true,
	MaxLevel = 1,
	Levels = {
		{ Damage = 52, Cooldown = 0.95, Projectiles = 1, Range = 9.5, Angle = 360 },
	},
}

return config
