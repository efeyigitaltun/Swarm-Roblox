--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_ring_copper_band",
	Rarity = "Common",
	Slot = "Ring",
	DisplayNameKey = "Item.CopperBand.Name",
	IconAssetId = "rbxassetid://83305674559628",
	StatPool = { "DamageReduction", "PickupRange", "Damage" },
}

return config
