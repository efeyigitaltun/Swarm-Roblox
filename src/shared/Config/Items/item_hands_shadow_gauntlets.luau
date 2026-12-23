--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_hands_shadow_gauntlets",
	Rarity = "Legendary",
	Slot = "Hands",
	DisplayNameKey = "Item.ShadowGauntlets.Name",
	IconAssetId = "rbxassetid://120248121989289",
	ModelName = "ShadowGauntlets",
	StatPool = { "Damage", "CritChance", "AttackSpeed" },
}

return config
