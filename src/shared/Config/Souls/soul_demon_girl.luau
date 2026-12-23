--!strict
-- Demon Girl (Uncommon): ona vuran düşman yanar.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_demon_girl",
	DisplayNameKey = "Soul.DemonGirl.Name",
	DescriptionKey = "Soul.DemonGirl.Desc",
	ModelName = "DemonGirl",
	IconAssetId = "rbxassetid://127662452468935",
	Rarity = "Uncommon",
	Tiers = { { HealthRegen = 0.5 } },
	ShardCostPerTier = { 0 },
	Passive = { BurnPerSecond = 8, BurnDuration = 3 },
}

return config
