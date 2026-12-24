--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_body_checkered_haori",
	Rarity = "Rare",
	Slot = "Body",
	DisplayNameKey = "Item.CheckeredHaori.Name",
	IconAssetId = "rbxassetid://74918650446269",
	ModelName = "CheckeredHaori",
	StatPool = { "MaxHealth", "DamageReduction", "MoveSpeed" },
}

return config
