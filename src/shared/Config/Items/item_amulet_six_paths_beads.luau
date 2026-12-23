--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_amulet_six_paths_beads",
	Rarity = "Legendary",
	Slot = "Amulet",
	DisplayNameKey = "Item.SixPathsBeads.Name",
	IconAssetId = "rbxassetid://0",
	StatPool = { "Area", "Damage", "DamageReduction" },
}

return config
