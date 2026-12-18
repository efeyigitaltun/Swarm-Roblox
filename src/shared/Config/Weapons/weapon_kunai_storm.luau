--!strict
-- Kunai evosu: weapon_kunai son seviyesine (5) gelince buna dönüşür.
-- Evrim tek seviyedir: evrimden sonra seviye almaz, kart havuzundan çıkar (IsEvolution = true, MaxLevel = 1).
-- Denge (120 mobluk test alanında ölçülen sürü DPS'i): ~193. Common evo hedefi ~190-200.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_kunai_storm",
	DisplayNameKey = "Weapon.KunaiStorm.Name",
	DescriptionKey = "Weapon.KunaiStorm.Desc",
	ModelName = "KunaiStorm",
	IconAssetId = "rbxassetid://0",
	Rarity = "Common", -- kart çerçevesinin rengi (Common, Uncommon, Rare, Epic)
	IsStarter = false,
	IsEvolution = true,
	MaxLevel = 1,
	Levels = {
		{
			Damage = 20.9,
			Cooldown = 0.9,
			Projectiles = 9,
			Range = 56,
			Pierce = 1,
			ProjectileSpeed = 115,
			BossHitLimit = 4, -- bir atışta aynı bossa en fazla bu kadar kunai hasar verir (sürüyü etkilemez)
		},
	},
}

return config
