--!strict
-- Devil Child (Rare): yerden çıkan ellerle düşmanları tutar.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_devil_child",
	DisplayNameKey = "Soul.DevilChild.Name",
	DescriptionKey = "Soul.DevilChild.Desc",
	ModelName = "DevilChild",
	IconAssetId = "rbxassetid://134064911340025",
	Rarity = "Rare",
	Tiers = { {} },
	ShardCostPerTier = { 0 },
	Passive = { Interval = 6, Range = 25, Targets = 3, HoldTime = 1 },
	Skill = { Cooldown = 16, Range = 18, FreezeTime = 1.5, Damage = 50 },
}

return config
