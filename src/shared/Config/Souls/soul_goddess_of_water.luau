--!strict
-- Goddess of Water (Uncommon): Interval sn'de bir takımı iyileştirir, karşılığında daha az altın.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_goddess_of_water",
	DisplayNameKey = "Soul.GoddessOfWater.Name",
	DescriptionKey = "Soul.GoddessOfWater.Desc",
	ModelName = "GoddessOfWater",
	IconAssetId = "rbxassetid://122400689028091",
	Rarity = "Uncommon",
	Tiers = { { GoldGain = -0.1 } },
	ShardCostPerTier = { 0 },
	Passive = { Interval = 20, Range = 30, Heal = 12 },
}

return config
