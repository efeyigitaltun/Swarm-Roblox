--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_hands_steel_arm",
	Rarity = "Rare",
	Slot = "Hands",
	DisplayNameKey = "Item.SteelArm.Name",
	IconAssetId = "rbxassetid://124614054218969",
	ModelName = "SteelArm",
	StatPool = { "Damage", "DamageReduction", "Area" },
}

return config
