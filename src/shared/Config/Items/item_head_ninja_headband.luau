--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_head_ninja_headband",
	Rarity = "Common",
	Slot = "Head",
	DisplayNameKey = "Item.NinjaHeadband.Name",
	IconAssetId = "rbxassetid://116320121963349",
	ModelName = "NinjaHeadband",
	StatPool = { "CritChance", "AttackSpeed", "Luck" },
}

return config
