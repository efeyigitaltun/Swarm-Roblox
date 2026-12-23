--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_body_scout_cloak",
	Rarity = "Common",
	Slot = "Body",
	DisplayNameKey = "Item.ScoutCloak.Name",
	IconAssetId = "rbxassetid://0",
	ModelName = "ScoutCloak",
	StatPool = { "MoveSpeed", "AttackSpeed", "PickupRange" },
}

return config
