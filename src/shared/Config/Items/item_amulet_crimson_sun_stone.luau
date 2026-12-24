--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_amulet_crimson_sun_stone",
	Rarity = "Epic",
	Slot = "Amulet",
	DisplayNameKey = "Item.CrimsonSunStone.Name",
	IconAssetId = "rbxassetid://99677150916261",
	StatPool = { "Area", "CritDamage", "MaxHealth" },
}

return config
