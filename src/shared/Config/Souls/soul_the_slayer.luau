--!strict
-- The Slayer (Legendary): run seviyesiyle güçlenir; delici ışınlar, cehennem alevi.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_the_slayer",
	DisplayNameKey = "Soul.TheSlayer.Name",
	DescriptionKey = "Soul.TheSlayer.Desc",
	ModelName = "TheSlayer",
	IconAssetId = "rbxassetid://128746903154729",
	Rarity = "Legendary",
	Tiers = { {} },
	ShardCostPerTier = { 0 },
	Passive = { DamagePerLevel = 0.01, MaxDamageBonus = 0.25 },
	Skill = { Cooldown = 12, Range = 45, Radius = 2.5, Targets = 3, Angle = 24, Damage = 80 },
	Ultimate = { Cooldown = 75, Range = 40, Radius = 22, Duration = 4, DamagePerSecond = 110 },
}

return config
