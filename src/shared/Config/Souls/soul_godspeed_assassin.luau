--!strict
-- Godspeed Assassin (Epic): kendiliğinden kaçınır; zincir yıldırım ve yıldırım hızı.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_godspeed_assassin",
	DisplayNameKey = "Soul.GodspeedAssassin.Name",
	DescriptionKey = "Soul.GodspeedAssassin.Desc",
	ModelName = "GodspeedAssassin",
	IconAssetId = "rbxassetid://126003526133382",
	Rarity = "Epic",
	Tiers = { {} },
	ShardCostPerTier = { 0 },
	Passive = { Interval = 15, Damage = 40 },
	Skill = { Cooldown = 13, Range = 25, Targets = 8, SpreadRange = 12, Damage = 55 },
	Ultimate = {
		Cooldown = 65,
		Duration = 8,
		MoveSpeed = 0.6,
		AttackSpeed = 0.4,
		Radius = 5,
		Damage = 30,
		Interval = 1,
	},
}

return config
