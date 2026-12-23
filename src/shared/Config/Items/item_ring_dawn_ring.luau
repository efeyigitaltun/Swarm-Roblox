--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_ring_dawn_ring",
	Rarity = "Epic",
	Slot = "Ring",
	DisplayNameKey = "Item.DawnRing.Name",
	IconAssetId = "rbxassetid://0",
	StatPool = { "Damage", "CritChance", "CritDamage" },
}

return config
