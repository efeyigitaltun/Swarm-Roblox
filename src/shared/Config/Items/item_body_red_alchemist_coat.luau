--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_body_red_alchemist_coat",
	Rarity = "Rare",
	Slot = "Body",
	DisplayNameKey = "Item.RedAlchemistCoat.Name",
	IconAssetId = "rbxassetid://87004034015525",
	ModelName = "RedAlchemistCoat",
	StatPool = { "Area", "Damage", "Luck" },
}

return config
