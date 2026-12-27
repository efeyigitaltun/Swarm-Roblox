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
	-- 1. seviye Soul'un kendi statı, sonraki her seviye üstüne eklenir (Ekin: sadece stat).
	Tiers = {
		{},
		{ AttackSpeed = 0.02, MaxHealth = 4 },
		{ AttackSpeed = 0.02, MaxHealth = 4 },
		{ AttackSpeed = 0.02, MaxHealth = 4 },
		{ AttackSpeed = 0.02, MaxHealth = 4 },
	},
	ShardCostPerTier = { 0, 5, 10, 20, 30 },
	Passive = { Interval = 15, Damage = 40 },
	Skill = {
		IconAssetId = "rbxassetid://70932458545007",
		Cooldown = 13,
		Range = 25,
		Targets = 8,
		SpreadRange = 12,
		Damage = 55,
	},
	Ultimate = {
		IconAssetId = "rbxassetid://119295366496875",
		Cooldown = 65,
		Duration = 12,
		MoveSpeed = 0.6,
		AttackSpeed = 0.4,
		DamageReduction = 0.5,
		Radius = 7.5,
		Damage = 30,
		Interval = 1,
	},
}

return config
