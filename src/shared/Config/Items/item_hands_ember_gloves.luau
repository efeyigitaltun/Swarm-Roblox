--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_hands_ember_gloves",
	Slot = "Hands",
	DisplayNameKey = "Item.EmberGloves.Name",
	IconAssetId = "rbxassetid://0",
	Retired = true, -- sandıktan çıkmaz, eski kayıtlarda çalışır
	StatPool = { "Damage", "AttackSpeed", "CritChance" },
}

return config
