--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_feet_engine_boots",
	Rarity = "Epic",
	Slot = "Feet",
	DisplayNameKey = "Item.EngineBoots.Name",
	IconAssetId = "rbxassetid://92382137374153",
	ModelName = "EngineBoots",
	StatPool = { "MoveSpeed", "AttackSpeed", "PickupRange" },
}

return config
