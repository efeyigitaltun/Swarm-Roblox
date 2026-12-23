--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_amulet_basement_key",
	Rarity = "Common",
	Slot = "Amulet",
	DisplayNameKey = "Item.BasementKey.Name",
	IconAssetId = "rbxassetid://0",
	StatPool = { "PickupRange", "MoveSpeed", "Luck" },
}

return config
