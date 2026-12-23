--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_feet_wooden_geta",
	Rarity = "Rare",
	Slot = "Feet",
	DisplayNameKey = "Item.WoodenGeta.Name",
	IconAssetId = "rbxassetid://79523520323033",
	ModelName = "WoodenGeta",
	StatPool = { "Luck", "PickupRange", "DamageReduction" },
}

return config
