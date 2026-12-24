--!strict
-- Desert Bandit (Common): her Interval sn'de en yakın düşmana Hits hızlı pençe.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_desert_bandit",
	DisplayNameKey = "Soul.DesertBandit.Name",
	DescriptionKey = "Soul.DesertBandit.Desc",
	ModelName = "DesertBandit",
	IconAssetId = "rbxassetid://109098223466170",
	Rarity = "Common",
	-- 1. seviye Soul'un kendi statı, sonraki her seviye üstüne eklenir (Ekin: sadece stat).
	Tiers = {
		{},
		{ AttackSpeed = 0.01, MaxHealth = 2 },
		{ AttackSpeed = 0.01, MaxHealth = 2 },
		{ AttackSpeed = 0.01, MaxHealth = 2 },
		{ AttackSpeed = 0.01, MaxHealth = 2 },
	},
	ShardCostPerTier = { 0, 3, 6, 10, 15 },
	Passive = { Interval = 6, Hits = 5, HitInterval = 0.1, Damage = 8, Range = 30 },
}

return config
