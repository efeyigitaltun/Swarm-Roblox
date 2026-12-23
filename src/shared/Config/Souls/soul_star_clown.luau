--!strict
-- The Star Clown (Uncommon): pasifi sadece stat.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_star_clown",
	DisplayNameKey = "Soul.StarClown.Name",
	DescriptionKey = "Soul.StarClown.Desc",
	ModelName = "StarClown",
	IconAssetId = "rbxassetid://84519149525734",
	Rarity = "Uncommon",
	Tiers = { { DodgeChance = 0.1 } },
	ShardCostPerTier = { 0 },
}

return config
