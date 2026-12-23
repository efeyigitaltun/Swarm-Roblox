--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_ring_card_collectors_ring",
	Rarity = "Common",
	Slot = "Ring",
	DisplayNameKey = "Item.CardCollectorsRing.Name",
	IconAssetId = "rbxassetid://121821950837200",
	StatPool = { "Luck", "PickupRange", "CritChance" },
}

return config
