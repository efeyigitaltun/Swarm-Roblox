--!strict
-- Weapon Master (Common): Shuriken, Katana ve Kunai (evrimleri dahil) daha çok vurur.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_weapon_master",
	DisplayNameKey = "Soul.WeaponMaster.Name",
	DescriptionKey = "Soul.WeaponMaster.Desc",
	ModelName = "WeaponMaster",
	IconAssetId = "rbxassetid://125936514832899",
	Rarity = "Common",
	-- 1. seviye Soul'un kendi statı, sonraki her seviye üstüne eklenir (Ekin: sadece stat).
	Tiers = {
		{},
		{ Damage = 0.01, MaxHealth = 2 },
		{ Damage = 0.01, MaxHealth = 2 },
		{ Damage = 0.01, MaxHealth = 2 },
		{ Damage = 0.01, MaxHealth = 2 },
	},
	ShardCostPerTier = { 0, 3, 6, 10, 15 },
	Passive = { DamageBonus = 0.12 },
}

return config
