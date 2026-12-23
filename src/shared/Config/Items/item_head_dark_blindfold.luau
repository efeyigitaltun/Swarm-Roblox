--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_head_dark_blindfold",
	Rarity = "Epic",
	Slot = "Head",
	DisplayNameKey = "Item.DarkBlindfold.Name",
	IconAssetId = "rbxassetid://74759671605630",
	ModelName = "DarkBlindfold",
	StatPool = { "Area", "CritChance", "DamageReduction" },
}

return config
