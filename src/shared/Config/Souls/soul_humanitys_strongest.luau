--!strict
-- Humanity's Strongest (Rare): bosslara güçlü; Q en güçlü düşmana uçup Hits kez keser.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_humanitys_strongest",
	DisplayNameKey = "Soul.HumanitysStrongest.Name",
	DescriptionKey = "Soul.HumanitysStrongest.Desc",
	ModelName = "HumanitysStrongest",
	IconAssetId = "rbxassetid://130259283392591",
	Rarity = "Rare",
	Tiers = { { BossDamage = 0.15, MoveSpeed = 0.08 } },
	ShardCostPerTier = { 0 },
	Skill = { Cooldown = 14, Range = 35, Hits = 4, Damage = 30 },
}

return config
