--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_amulet_wolf_fang_necklace",
	Rarity = "Common",
	Slot = "Amulet",
	DisplayNameKey = "Item.WolfFangNecklace.Name",
	IconAssetId = "rbxassetid://0",
	StatPool = { "AttackSpeed", "MoveSpeed", "CritChance" },
}

return config
