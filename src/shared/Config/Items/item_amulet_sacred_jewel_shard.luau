--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_amulet_sacred_jewel_shard",
	Rarity = "Legendary",
	Slot = "Amulet",
	DisplayNameKey = "Item.SacredJewelShard.Name",
	IconAssetId = "rbxassetid://94382377645376",
	StatPool = { "Luck", "CritChance", "CritDamage" },
}

return config
