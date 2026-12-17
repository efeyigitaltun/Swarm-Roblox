--!strict
-- ŞABLON: yeni silah için bu dosyayı kopyalayın, adını silahın ID'si yapın (weapon_xxx.luau).
-- Bu dosyada sadece veri olur; davranış src/server/Weapons/<aynı id>.luau içinde.
-- Tam örnek: weapon_kunai.luau
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_template",
	DisplayNameKey = "Weapon.Template.Name",
	DescriptionKey = "Weapon.Template.Desc",
	ModelName = "WeaponTemplate",
	IconAssetId = "rbxassetid://0",
	Rarity = "Common", -- kart çerçevesinin rengi; evo, temel silahın nadirliğini alır
	IsStarter = false,
	MaxLevel = 3,
	Levels = {
		{ Damage = 10, Cooldown = 1.0, Projectiles = 1, Range = 30 },
		{ Damage = 14, Cooldown = 0.9, Projectiles = 1, Range = 32 },
		{ Damage = 18, Cooldown = 0.8, Projectiles = 2, Range = 34 },
	},
	EvolvesInto = nil,
}

return config
