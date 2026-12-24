--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_body_crimson_dawn_cloak",
	Rarity = "Legendary",
	Slot = "Body",
	DisplayNameKey = "Item.CrimsonDawnCloak.Name",
	IconAssetId = "rbxassetid://78277527928165",
	ModelName = "CrimsonDawnCloak",
	StatPool = { "Damage", "CritDamage", "MoveSpeed" },
}

return config
