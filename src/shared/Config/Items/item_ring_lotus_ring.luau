--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_ring_lotus_ring",
	Rarity = "Rare",
	Slot = "Ring",
	DisplayNameKey = "Item.LotusRing.Name",
	IconAssetId = "rbxassetid://72925548639986",
	StatPool = { "MaxHealth", "DamageReduction", "Luck" },
}

return config
