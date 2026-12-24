--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_hands_bandaged_hands",
	Rarity = "Common",
	Slot = "Hands",
	DisplayNameKey = "Item.BandagedHands.Name",
	IconAssetId = "rbxassetid://115382616117083",
	ModelName = "BandagedHands",
	StatPool = { "CritChance", "AttackSpeed", "CritDamage" },
}

return config
