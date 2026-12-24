--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_head_fox_mask",
	Rarity = "Rare",
	Slot = "Head",
	DisplayNameKey = "Item.FoxMask.Name",
	IconAssetId = "rbxassetid://84813887659655",
	ModelName = "FoxMask",
	StatPool = { "CritChance", "MoveSpeed", "DamageReduction" },
}

return config
