--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_feet_wind_boots",
	Slot = "Feet",
	DisplayNameKey = "Item.WindBoots.Name",
	IconAssetId = "rbxassetid://0",
	StatPool = { "MoveSpeed", "PickupRange", "AttackSpeed" },
}

return config
