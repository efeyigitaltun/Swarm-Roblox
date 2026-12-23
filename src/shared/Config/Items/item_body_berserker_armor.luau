--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_body_berserker_armor",
	Rarity = "Mythic",
	Slot = "Body",
	DisplayNameKey = "Item.BerserkerArmor.Name",
	IconAssetId = "rbxassetid://0",
	ModelName = "BerserkerArmor",
	StatPool = { "Damage", "AttackSpeed", "MaxHealth" },
}

return config
