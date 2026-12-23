--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_hands_berserker_gauntlets",
	Rarity = "Mythic",
	Slot = "Hands",
	DisplayNameKey = "Item.BerserkerGauntlets.Name",
	IconAssetId = "rbxassetid://138059704910998",
	ModelName = "BerserkerGauntlets",
	StatPool = { "Damage", "AttackSpeed", "CritDamage" },
}

return config
