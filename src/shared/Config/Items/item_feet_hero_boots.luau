--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_feet_hero_boots",
	Rarity = "Legendary",
	Slot = "Feet",
	DisplayNameKey = "Item.HeroBoots.Name",
	IconAssetId = "rbxassetid://122100844983727",
	ModelName = "HeroBoots",
	StatPool = { "Damage", "MaxHealth", "DamageReduction" },
}

return config
