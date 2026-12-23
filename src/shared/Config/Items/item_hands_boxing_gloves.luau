--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_hands_boxing_gloves",
	Rarity = "Common",
	Slot = "Hands",
	DisplayNameKey = "Item.BoxingGloves.Name",
	IconAssetId = "rbxassetid://0",
	ModelName = "BoxingGloves",
	StatPool = { "Damage", "AttackSpeed", "MaxHealth" },
}

return config
