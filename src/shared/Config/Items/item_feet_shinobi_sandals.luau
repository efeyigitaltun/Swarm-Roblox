--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_feet_shinobi_sandals",
	Rarity = "Common",
	Slot = "Feet",
	DisplayNameKey = "Item.ShinobiSandals.Name",
	IconAssetId = "rbxassetid://121968740435676",
	ModelName = "ShinobiSandals",
	StatPool = { "MoveSpeed", "AttackSpeed", "CritChance" },
}

return config
