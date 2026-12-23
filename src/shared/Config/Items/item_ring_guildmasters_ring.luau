--!strict
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.ItemConfig = {
	Id = "item_ring_guildmasters_ring",
	Rarity = "Mythic",
	Slot = "Ring",
	DisplayNameKey = "Item.GuildmastersRing.Name",
	IconAssetId = "rbxassetid://0",
	StatPool = { "Area", "Damage", "DamageReduction" },
}

return config
