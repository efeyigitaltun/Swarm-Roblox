--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_amulet_red_bead_necklace",
	Rarity = "Epic",
	Slot = "Amulet",
	DisplayNameKey = "Item.RedBeadNecklace.Name",
	IconAssetId = "rbxassetid://100416011450096",
	StatPool = { "Damage", "Area", "AttackSpeed" },
}

return config
