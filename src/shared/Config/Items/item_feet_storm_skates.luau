--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_feet_storm_skates",
	Rarity = "Rare",
	Slot = "Feet",
	DisplayNameKey = "Item.StormSkates.Name",
	IconAssetId = "rbxassetid://140188554249518",
	ModelName = "StormSkates",
	StatPool = { "MoveSpeed", "AttackSpeed", "Area" },
}

return config
