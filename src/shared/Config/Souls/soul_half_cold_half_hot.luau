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
	Tiers = { {} },
	ShardCostPerTier = { 0 },
	Passive = { Slow = 0.2, SlowDuration = 2, BurnPerSecond = 5, BurnDuration = 2 },
	Skill = { Cooldown = 16, Range = 25, Angle = 90, FreezeTime = 1.5, Damage = 50 },
}

return config
