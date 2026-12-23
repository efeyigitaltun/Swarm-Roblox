--!strict
-- Pirate Hunter (Epic): üç kılıç: güçlü kritikler, keserek atılma, düşmanları çeken kılıç hortumu.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_pirate_hunter",
	DisplayNameKey = "Soul.PirateHunter.Name",
	DescriptionKey = "Soul.PirateHunter.Desc",
	ModelName = "PirateHunter",
	IconAssetId = "rbxassetid://75878879537949",
	Rarity = "Epic",
	Tiers = { { CritChance = 0.08 } },
	ShardCostPerTier = { 0 },
	Passive = { CritBonus = 0.2 },
	Skill = { Cooldown = 14, Range = 22, Radius = 4, Damage = 90 },
	Ultimate = { Cooldown = 60, Range = 12, Radius = 20, Duration = 4, DamagePerSecond = 80, Pull = 16 },
}

return config
