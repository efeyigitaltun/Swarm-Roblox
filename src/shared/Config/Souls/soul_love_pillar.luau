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
	Tiers = { { Area = 0.12, MaxHealth = 15 } },
	ShardCostPerTier = { 0 },
	Skill = { Cooldown = 14, Range = 18, Hits = 6, Damage = 16 },
	Ultimate = {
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
