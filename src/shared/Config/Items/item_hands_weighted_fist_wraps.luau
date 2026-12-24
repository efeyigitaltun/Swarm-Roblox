--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_hands_weighted_fist_wraps",
	Rarity = "Common",
	Slot = "Hands",
	DisplayNameKey = "Item.WeightedFistWraps.Name",
	IconAssetId = "rbxassetid://73307054694130",
	ModelName = "WeightedFistWraps",
	StatPool = { "AttackSpeed", "Damage", "MoveSpeed" },
}

return config
