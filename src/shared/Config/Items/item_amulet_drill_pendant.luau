--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_amulet_drill_pendant",
	Rarity = "Common",
	Slot = "Amulet",
	DisplayNameKey = "Item.DrillPendant.Name",
	IconAssetId = "rbxassetid://91924474637378",
	StatPool = { "Damage", "Area", "CritDamage" },
}

return config
