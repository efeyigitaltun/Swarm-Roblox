--!strict
-- Half-Cold Half-Hot (Rare): vuruşları sırayla yavaşlatır ve yakar; Q önünü önce dondurur, sonra yakar.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_half_cold_half_hot",
	DisplayNameKey = "Soul.HalfColdHalfHot.Name",
	DescriptionKey = "Soul.HalfColdHalfHot.Desc",
	ModelName = "HalfColdHalfHot",
	IconAssetId = "rbxassetid://132136090642684",
	Rarity = "Rare",
	-- 1. seviye Soul'un kendi statı, sonraki her seviye üstüne eklenir (Ekin: sadece stat).
	Tiers = {
		{},
		{ Area = 0.015, MaxHealth = 3 },
		{ Area = 0.015, MaxHealth = 3 },
		{ Area = 0.015, MaxHealth = 3 },
		{ Area = 0.015, MaxHealth = 3 },
	},
	ShardCostPerTier = { 0, 4, 8, 14, 20 },
	Passive = { Slow = 0.2, SlowDuration = 2, BurnPerSecond = 5, BurnDuration = 2 },
	Skill = {
		IconAssetId = "rbxassetid://110152620243780",
		Cooldown = 16,
		Range = 25,
		Angle = 90,
		FreezeTime = 1.5,
		Damage = 50,
	},
}

return config
