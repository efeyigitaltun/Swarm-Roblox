--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_body_white_admiral_coat",
	Rarity = "Legendary",
	Slot = "Body",
	DisplayNameKey = "Item.WhiteAdmiralCoat.Name",
	IconAssetId = "rbxassetid://116657206408073",
	ModelName = "WhiteAdmiralCoat",
	StatPool = { "Area", "DamageReduction", "MaxHealth" },
}

return config
