--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_hands_grenade_gauntlets",
	Rarity = "Epic",
	Slot = "Hands",
	DisplayNameKey = "Item.GrenadeGauntlets.Name",
	IconAssetId = "rbxassetid://122862897561844",
	ModelName = "GrenadeGauntlets",
	StatPool = { "Damage", "Area", "CritDamage" },
}

return config
