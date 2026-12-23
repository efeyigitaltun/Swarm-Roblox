--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_amulet_white_whistle",
	Rarity = "Rare",
	Slot = "Amulet",
	DisplayNameKey = "Item.WhiteWhistle.Name",
	IconAssetId = "rbxassetid://0",
	StatPool = { "PickupRange", "Luck", "MaxHealth" },
}

return config
