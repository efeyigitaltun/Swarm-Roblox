--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_amulet_moon_charm",
	Slot = "Amulet",
	DisplayNameKey = "Item.MoonCharm.Name",
	IconAssetId = "rbxassetid://0",
	Retired = true, -- sandıktan çıkmaz, eski kayıtlarda çalışır
	StatPool = { "Area", "Damage", "PickupRange" },
}

return config
