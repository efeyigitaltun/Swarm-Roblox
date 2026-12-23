--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_feet_berserker_greaves",
	Rarity = "Mythic",
	Slot = "Feet",
	DisplayNameKey = "Item.BerserkerGreaves.Name",
	IconAssetId = "rbxassetid://129455458547601",
	ModelName = "BerserkerGreaves",
	StatPool = { "Damage", "MoveSpeed", "MaxHealth" },
}

return config
