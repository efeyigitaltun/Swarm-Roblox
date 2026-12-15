--!strict
-- F2-6 Mermi sayısı: her kart +1 mermi (nadirlik çarpmaz, StatRules.IntegerStats); tavan +5.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.PassiveCardConfig = {
	Id = "passive_projectile_count",
	DisplayNameKey = "Passive.Multishot.Name",
	DescriptionKey = "Passive.Multishot.Desc",
	IconAssetId = "rbxassetid://0",
	StatPerLevel = { ProjectileCount = 1 },
}

return config
