--!strict
-- Fang Over Fang (Common): canı az (Threshold) düşmanlara fazla hasar; PickupRange taban 8 stud'un %30'u.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_fang_over_fang",
	DisplayNameKey = "Soul.FangOverFang.Name",
	DescriptionKey = "Soul.FangOverFang.Desc",
	ModelName = "FangOverFang",
	IconAssetId = "rbxassetid://137631947662649",
	Rarity = "Common",
	-- 1. seviye Soul'un kendi statı, sonraki her seviye üstüne eklenir (Ekin: sadece stat).
	Tiers = {
		{ PickupRange = 2.4 },
		{ Damage = 0.01, MaxHealth = 2 },
		{ Damage = 0.01, MaxHealth = 2 },
		{ Damage = 0.01, MaxHealth = 2 },
		{ Damage = 0.01, MaxHealth = 2 },
	},
	ShardCostPerTier = { 0, 3, 6, 10, 15 },
	Passive = { Threshold = 0.4, DamageBonus = 0.1 },
}

return config
