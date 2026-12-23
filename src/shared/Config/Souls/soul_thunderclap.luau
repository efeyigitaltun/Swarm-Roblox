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
	Tiers = { {} },
	ShardCostPerTier = { 0 },
	Passive = { Threshold = 0.4, AttackSpeed = 0.2 },
	Skill = { Cooldown = 14, Range = 30, Radius = 4, Damage = 60, Hits = 3 },
}

return config
