--!strict
-- Thunderclap (Rare): canı azken hızlanan şimşek; Q ile yolundakileri keserek atılır, canı azken Hits kez üst üste.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_thunderclap",
	DisplayNameKey = "Soul.Thunderclap.Name",
	DescriptionKey = "Soul.Thunderclap.Desc",
	ModelName = "Thunderclap",
	IconAssetId = "rbxassetid://104328885680825",
	Rarity = "Rare",
	-- 1. seviye Soul'un kendi statı, sonraki her seviye üstüne eklenir (Ekin: sadece stat).
	Tiers = {
		{},
		{ AttackSpeed = 0.015, MaxHealth = 3 },
		{ AttackSpeed = 0.015, MaxHealth = 3 },
		{ AttackSpeed = 0.015, MaxHealth = 3 },
		{ AttackSpeed = 0.015, MaxHealth = 3 },
	},
	ShardCostPerTier = { 0, 4, 8, 14, 20 },
	Passive = { Threshold = 0.4, AttackSpeed = 0.2 },
	Skill = {
		IconAssetId = "rbxassetid://89619479593446",
		Cooldown = 14,
		CastTime = 0.15, -- çömelip elini kılıca götürme
		Range = 30,
		Radius = 4,
		Damage = 60,
		Hits = 3,
		Protection = 0.5,
	},
}

return config
