--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_head_bone_mask",
	Slot = "Head",
	DisplayNameKey = "Item.BoneMask.Name",
	IconAssetId = "rbxassetid://0",
	ModelName = "BoneMask",
	StatPool = { "Damage", "CritDamage", "Area" },
}

return config
