--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_body_midnight_coat",
	Rarity = "Epic",
	Slot = "Body",
	DisplayNameKey = "Item.MidnightCoat.Name",
	IconAssetId = "rbxassetid://110825060473343",
	ModelName = "MidnightCoat",
	StatPool = { "AttackSpeed", "CritChance", "CritDamage" },
}

return config
