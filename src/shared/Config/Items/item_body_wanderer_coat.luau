--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_body_wanderer_coat",
	Slot = "Body",
	DisplayNameKey = "Item.WandererCoat.Name",
	IconAssetId = "rbxassetid://0",
	StatPool = { "MaxHealth", "DamageReduction", "MoveSpeed" },
}

return config
