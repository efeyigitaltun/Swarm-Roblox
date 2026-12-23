--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_hands_butlers_white_gloves",
	Rarity = "Epic",
	Slot = "Hands",
	DisplayNameKey = "Item.ButlersWhiteGloves.Name",
	IconAssetId = "rbxassetid://109403896688213",
	ModelName = "ButlersWhiteGloves",
	StatPool = { "AttackSpeed", "CritChance", "Luck" },
}

return config
