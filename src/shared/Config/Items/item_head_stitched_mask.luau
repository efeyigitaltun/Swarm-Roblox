--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_head_stitched_mask",
	Rarity = "Rare",
	Slot = "Head",
	DisplayNameKey = "Item.StitchedMask.Name",
	IconAssetId = "rbxassetid://107581881232399",
	ModelName = "StitchedMask",
	StatPool = { "MaxHealth", "DamageReduction", "CritDamage" },
}

return config
