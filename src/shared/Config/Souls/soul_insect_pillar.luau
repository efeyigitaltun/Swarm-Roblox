--!strict
-- Insect Pillar (Rare): vuruşları zehirler; Q yakındaki Targets düşmana saplanır ve kesin zehirler.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_insect_pillar",
	DisplayNameKey = "Soul.InsectPillar.Name",
	DescriptionKey = "Soul.InsectPillar.Desc",
	ModelName = "InsectPillar",
	IconAssetId = "rbxassetid://110660108724783",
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
	Passive = { PoisonChance = 0.15, PoisonPerSecond = 6, PoisonDuration = 4 },
	Skill = { IconAssetId = "rbxassetid://116311531515058", Cooldown = 15, Range = 20, Targets = 8, Damage = 35 },
}

return config
