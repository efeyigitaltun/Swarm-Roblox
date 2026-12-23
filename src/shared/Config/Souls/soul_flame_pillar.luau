--!strict
-- Flame Pillar (Epic): canı azaldıkça güçlenir; yanan iz bırakan atılma, önünde süren alev.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_flame_pillar",
	DisplayNameKey = "Soul.FlamePillar.Name",
	DescriptionKey = "Soul.FlamePillar.Desc",
	ModelName = "FlamePillar",
	IconAssetId = "rbxassetid://89642730862707",
	Rarity = "Epic",
	Tiers = { {} },
	ShardCostPerTier = { 0 },
	Passive = { MaxDamageBonus = 0.25 },
	Skill = { Cooldown = 14, Range = 25, Radius = 4, Damage = 80, TrailDuration = 3, BurnPerSecond = 10 },
	Ultimate = { Cooldown = 70, Range = 15, Width = 12, Duration = 8, DamagePerSecond = 40 },
}

return config
