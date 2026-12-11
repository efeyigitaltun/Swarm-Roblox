--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_head_scout_hood",
	Slot = "Head",
	DisplayNameKey = "Item.ScoutHood.Name",
	IconAssetId = "rbxassetid://0",
	StatPool = { "MaxHealth", "DamageReduction", "Luck" },
}

return config
