--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_hands_hero_gloves",
	Rarity = "Legendary",
	Slot = "Hands",
	DisplayNameKey = "Item.HeroGloves.Name",
	IconAssetId = "rbxassetid://113350348181565",
	ModelName = "HeroGloves",
	StatPool = { "Damage", "CritDamage", "MaxHealth" },
}

return config
