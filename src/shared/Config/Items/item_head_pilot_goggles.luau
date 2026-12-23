--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_head_pilot_goggles",
	Rarity = "Common",
	Slot = "Head",
	DisplayNameKey = "Item.PilotGoggles.Name",
	IconAssetId = "rbxassetid://0",
	ModelName = "PilotGoggles",
	StatPool = { "PickupRange", "Luck", "AttackSpeed" },
}

return config
