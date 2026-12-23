--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_ring_swordsmans_ring",
	Rarity = "Common",
	Slot = "Ring",
	DisplayNameKey = "Item.SwordsmansRing.Name",
	IconAssetId = "rbxassetid://100633574674185",
	StatPool = { "AttackSpeed", "CritDamage", "MaxHealth" },
}

return config
