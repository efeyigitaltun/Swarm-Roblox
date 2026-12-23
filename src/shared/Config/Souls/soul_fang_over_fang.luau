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
	Tiers = { { PickupRange = 2.4 } },
	ShardCostPerTier = { 0 },
	Passive = { Threshold = 0.3, DamageBonus = 0.08 },
}

return config
