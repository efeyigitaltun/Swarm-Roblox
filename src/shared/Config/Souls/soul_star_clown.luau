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
	-- 1. seviye Soul'un kendi statı, sonraki her seviye üstüne eklenir (Ekin: sadece stat).
	Tiers = {
		{ DodgeChance = 0.12 },
		{ MoveSpeed = 0.01, MaxHealth = 3 },
		{ MoveSpeed = 0.01, MaxHealth = 3 },
		{ MoveSpeed = 0.01, MaxHealth = 3 },
		{ MoveSpeed = 0.01, MaxHealth = 3 },
	},
	ShardCostPerTier = { 0, 3, 6, 10, 15 },
}

return config
