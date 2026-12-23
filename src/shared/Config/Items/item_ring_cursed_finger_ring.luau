--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_ring_cursed_finger_ring",
	Rarity = "Legendary",
	Slot = "Ring",
	DisplayNameKey = "Item.CursedFingerRing.Name",
	IconAssetId = "rbxassetid://105606216173273",
	StatPool = { "Damage", "CritChance", "CritDamage" },
}

return config
