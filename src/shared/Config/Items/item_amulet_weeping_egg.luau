--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_amulet_weeping_egg",
	Rarity = "Mythic",
	Slot = "Amulet",
	DisplayNameKey = "Item.WeepingEgg.Name",
	IconAssetId = "rbxassetid://71617003184919",
	StatPool = { "Damage", "CritDamage", "Area" },
}

return config
