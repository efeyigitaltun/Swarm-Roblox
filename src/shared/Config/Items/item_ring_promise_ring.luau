--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_ring_promise_ring",
	Rarity = "Legendary",
	Slot = "Ring",
	DisplayNameKey = "Item.PromiseRing.Name",
	IconAssetId = "rbxassetid://0",
	StatPool = { "Damage", "MaxHealth", "Area" },
}

return config
