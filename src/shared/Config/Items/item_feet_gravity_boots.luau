--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_feet_gravity_boots",
	Rarity = "Epic",
	Slot = "Feet",
	DisplayNameKey = "Item.GravityBoots.Name",
	IconAssetId = "rbxassetid://0",
	ModelName = "GravityBoots",
	StatPool = { "Damage", "DamageReduction", "MoveSpeed" },
}

return config
