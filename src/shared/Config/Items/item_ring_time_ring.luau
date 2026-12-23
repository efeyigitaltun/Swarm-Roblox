--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_ring_time_ring",
	Rarity = "Rare",
	Slot = "Ring",
	DisplayNameKey = "Item.TimeRing.Name",
	IconAssetId = "rbxassetid://0",
	StatPool = { "AttackSpeed", "MoveSpeed", "Area" },
}

return config
