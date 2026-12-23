--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_body_hunters_green_jacket",
	Rarity = "Common",
	Slot = "Body",
	DisplayNameKey = "Item.HuntersGreenJacket.Name",
	IconAssetId = "rbxassetid://94838110984305",
	ModelName = "HuntersGreenJacket",
	StatPool = { "Luck", "PickupRange", "MaxHealth" },
}

return config
