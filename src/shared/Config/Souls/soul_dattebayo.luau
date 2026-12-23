--!strict
-- Dattebayo (Legendary): canı azalınca yenilenir, gücünü takımla paylaşır, dönen dev shuriken.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_dattebayo",
	DisplayNameKey = "Soul.Dattebayo.Name",
	DescriptionKey = "Soul.Dattebayo.Desc",
	ModelName = "Dattebayo",
	IconAssetId = "rbxassetid://81507961802134",
	Rarity = "Legendary",
	Tiers = { {} },
	ShardCostPerTier = { 0 },
	Passive = { Threshold = 0.3, HealPerSecond = 6, HealDuration = 5, Interval = 60 },
	Skill = { Cooldown = 14, Range = 40, Duration = 3, HealPerSecond = 6, DamageBonus = 0.2, AttackSpeed = 0.2 },
	Ultimate = { Cooldown = 75, Range = 45, Radius = 22, Duration = 3, DamagePerSecond = 140 },
}

return config
