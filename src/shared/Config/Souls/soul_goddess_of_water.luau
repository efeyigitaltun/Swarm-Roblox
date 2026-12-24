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
	-- 1. seviye Soul'un kendi statı, sonraki her seviye üstüne eklenir (Ekin: sadece stat).
	Tiers = {
		{ GoldGain = -0.1 },
		{ DamageReduction = 0.006, MaxHealth = 3 },
		{ DamageReduction = 0.006, MaxHealth = 3 },
		{ DamageReduction = 0.006, MaxHealth = 3 },
		{ DamageReduction = 0.006, MaxHealth = 3 },
	},
	ShardCostPerTier = { 0, 3, 6, 10, 15 },
	Passive = { Interval = 20, Range = 30, Heal = 15 },
}

return config
