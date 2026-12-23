--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_head_bone_mask",
	Rarity = "Legendary",
	Slot = "Head",
	DisplayNameKey = "Item.BoneMask.Name",
	IconAssetId = "rbxassetid://94810979069620",
	ModelName = "BoneMask",
	StatPool = { "Damage", "CritDamage", "Area" },
}

return config
