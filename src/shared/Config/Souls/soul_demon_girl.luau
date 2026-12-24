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
	-- 1. seviye Soul'un kendi statı, sonraki her seviye üstüne eklenir (Ekin: sadece stat).
	Tiers = {
		{ HealthRegen = 0.6 },
		{ Damage = 0.012, MaxHealth = 3 },
		{ Damage = 0.012, MaxHealth = 3 },
		{ Damage = 0.012, MaxHealth = 3 },
		{ Damage = 0.012, MaxHealth = 3 },
	},
	ShardCostPerTier = { 0, 3, 6, 10, 15 },
	Passive = { BurnPerSecond = 10, BurnDuration = 3 },
}

return config
