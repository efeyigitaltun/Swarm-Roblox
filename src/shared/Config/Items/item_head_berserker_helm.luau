--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_head_berserker_helm",
	Rarity = "Mythic",
	Slot = "Head",
	DisplayNameKey = "Item.BerserkerHelm.Name",
	IconAssetId = "rbxassetid://0",
	ModelName = "BerserkerHelm",
	StatPool = { "Damage", "CritDamage", "MaxHealth" },
}

return config
