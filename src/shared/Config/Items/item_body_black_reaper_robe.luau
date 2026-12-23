--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_body_black_reaper_robe",
	Rarity = "Rare",
	Slot = "Body",
	DisplayNameKey = "Item.BlackReaperRobe.Name",
	IconAssetId = "rbxassetid://103982585319598",
	ModelName = "BlackReaperRobe",
	StatPool = { "Damage", "CritChance", "MoveSpeed" },
}

return config
