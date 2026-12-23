--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_hands_snap_gloves",
	Rarity = "Rare",
	Slot = "Hands",
	DisplayNameKey = "Item.SnapGloves.Name",
	IconAssetId = "rbxassetid://127642416197396",
	ModelName = "SnapGloves",
	StatPool = { "Area", "Damage", "CritChance" },
}

return config
