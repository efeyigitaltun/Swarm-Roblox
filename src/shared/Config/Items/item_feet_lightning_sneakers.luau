--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_feet_lightning_sneakers",
	Rarity = "Legendary",
	Slot = "Feet",
	DisplayNameKey = "Item.LightningSneakers.Name",
	IconAssetId = "rbxassetid://128680975445208",
	ModelName = "LightningSneakers",
	StatPool = { "MoveSpeed", "AttackSpeed", "CritDamage" },
}

return config
