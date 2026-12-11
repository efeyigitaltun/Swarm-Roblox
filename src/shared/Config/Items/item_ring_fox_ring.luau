--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_ring_fox_ring",
	Slot = "Ring",
	DisplayNameKey = "Item.FoxRing.Name",
	IconAssetId = "rbxassetid://0",
	StatPool = { "CritChance", "CritDamage", "Luck" },
}

return config
