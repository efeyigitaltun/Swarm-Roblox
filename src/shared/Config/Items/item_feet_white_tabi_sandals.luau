--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_feet_white_tabi_sandals",
	Rarity = "Common",
	Slot = "Feet",
	DisplayNameKey = "Item.WhiteTabiSandals.Name",
	IconAssetId = "rbxassetid://127423921190419",
	ModelName = "WhiteTabiSandals",
	StatPool = { "MoveSpeed", "CritChance", "MaxHealth" },
}

return config
