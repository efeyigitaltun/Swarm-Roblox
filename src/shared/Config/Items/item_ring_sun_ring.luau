--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_ring_sun_ring",
	Rarity = "Epic",
	Slot = "Ring",
	DisplayNameKey = "Item.SunRing.Name",
	IconAssetId = "rbxassetid://84593270384502",
	StatPool = { "Damage", "AttackSpeed", "Area" },
}

return config
