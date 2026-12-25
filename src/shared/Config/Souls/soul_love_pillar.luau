--!strict
-- Love Pillar (Epic): kırbaç kılıç: geniş alan, mermi kesen savurma, hızlandıran ulti.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_love_pillar",
	DisplayNameKey = "Soul.LovePillar.Name",
	DescriptionKey = "Soul.LovePillar.Desc",
	ModelName = "LovePillar",
	IconAssetId = "rbxassetid://126906309643808",
	Rarity = "Epic",
	-- 1. seviye Soul'un kendi statı, sonraki her seviye üstüne eklenir (Ekin: sadece stat).
	Tiers = {
		{ Area = 0.12, MaxHealth = 15 },
		{ Area = 0.02, MaxHealth = 4 },
		{ Area = 0.02, MaxHealth = 4 },
		{ Area = 0.02, MaxHealth = 4 },
		{ Area = 0.02, MaxHealth = 4 },
	},
	ShardCostPerTier = { 0, 5, 10, 20, 30 },
	Skill = { IconAssetId = "rbxassetid://105064298153421", Cooldown = 14, Range = 18, Hits = 6, Damage = 16 },
	Ultimate = {
		IconAssetId = "rbxassetid://122999625117848",
		Cooldown = 65,
		Duration = 8,
		AttackSpeed = 0.4,
		MoveSpeed = 0.25,
		Interval = 1,
		Range = 18,
		Damage = 25,
	},
}

return config
