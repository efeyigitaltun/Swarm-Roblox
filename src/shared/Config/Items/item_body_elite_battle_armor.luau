--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_body_elite_battle_armor",
	Rarity = "Epic",
	Slot = "Body",
	DisplayNameKey = "Item.EliteBattleArmor.Name",
	IconAssetId = "rbxassetid://90517361500155",
	ModelName = "EliteBattleArmor",
	StatPool = { "DamageReduction", "MaxHealth", "Damage" },
}

return config
