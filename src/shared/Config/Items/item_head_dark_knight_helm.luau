--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_head_dark_knight_helm",
	Rarity = "Legendary",
	Slot = "Head",
	DisplayNameKey = "Item.DarkKnightHelm.Name",
	IconAssetId = "rbxassetid://105060764460225",
	ModelName = "DarkKnightHelm",
	StatPool = { "DamageReduction", "MaxHealth", "Damage" },
}

return config
