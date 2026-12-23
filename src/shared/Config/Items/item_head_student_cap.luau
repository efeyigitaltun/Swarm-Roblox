--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_head_student_cap",
	Rarity = "Common",
	Slot = "Head",
	DisplayNameKey = "Item.StudentCap.Name",
	IconAssetId = "rbxassetid://94778512931175",
	ModelName = "StudentCap",
	StatPool = { "Damage", "CritChance", "MaxHealth" },
}

return config
