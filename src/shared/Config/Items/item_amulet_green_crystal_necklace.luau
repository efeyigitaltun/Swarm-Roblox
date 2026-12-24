--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_amulet_green_crystal_necklace",
	Rarity = "Rare",
	Slot = "Amulet",
	DisplayNameKey = "Item.GreenCrystalNecklace.Name",
	IconAssetId = "rbxassetid://100860990957738",
	StatPool = { "MaxHealth", "DamageReduction", "Luck" },
}

return config
