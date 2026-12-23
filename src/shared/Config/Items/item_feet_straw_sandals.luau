--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_feet_straw_sandals",
	Rarity = "Common",
	Slot = "Feet",
	DisplayNameKey = "Item.StrawSandals.Name",
	IconAssetId = "rbxassetid://0",
	ModelName = "StrawSandals",
	StatPool = { "MoveSpeed", "PickupRange", "Luck" },
}

return config
