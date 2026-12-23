--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_head_captain_straw_hat",
	Rarity = "Epic",
	Slot = "Head",
	DisplayNameKey = "Item.CaptainStrawHat.Name",
	IconAssetId = "rbxassetid://0",
	ModelName = "CaptainStrawHat",
	StatPool = { "Luck", "MaxHealth", "PickupRange" },
}

return config
