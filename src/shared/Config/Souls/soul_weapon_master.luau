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
	Tiers = { {} },
	ShardCostPerTier = { 0 },
	Passive = { DamageBonus = 0.1 },
}

return config
