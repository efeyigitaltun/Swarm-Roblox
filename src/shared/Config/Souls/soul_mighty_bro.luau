--!strict
-- The Mighty Bro (Uncommon): kendisi ve yakındaki takım arkadaşları daha çok vurur.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_mighty_bro",
	DisplayNameKey = "Soul.MightyBro.Name",
	DescriptionKey = "Soul.MightyBro.Desc",
	ModelName = "MightyBro",
	IconAssetId = "rbxassetid://95938517234642",
	Rarity = "Uncommon",
	Tiers = { {} },
	ShardCostPerTier = { 0 },
	Passive = { Range = 40, DamageBonus = 0.06 },
}

return config
