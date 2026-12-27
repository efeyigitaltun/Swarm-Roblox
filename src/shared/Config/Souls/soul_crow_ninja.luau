--!strict
-- Crow Ninja (Epic): öldürdükçe ve hasar yedikçe artan kaçınma, kara alev, dondurucu illüzyon (Ekin).
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_crow_ninja",
	DisplayNameKey = "Soul.CrowNinja.Name",
	DescriptionKey = "Soul.CrowNinja.Desc",
	ModelName = "CrowNinja",
	IconAssetId = "rbxassetid://112530144147583",
	Rarity = "Epic",
	-- 1. seviye Soul'un kendi statı, sonraki her seviye üstüne eklenir (Ekin: sadece stat).
	Tiers = {
		{},
		{ CritChance = 0.01, MaxHealth = 4 },
		{ CritChance = 0.01, MaxHealth = 4 },
		{ CritChance = 0.01, MaxHealth = 4 },
		{ CritChance = 0.01, MaxHealth = 4 },
	},
	ShardCostPerTier = { 0, 5, 10, 20, 30 },
	-- MaxDodge genel kaçınma tavanını (StatRules.Caps.DodgeChance) sadece bu Soul için aşar.
	Passive = { BaseDodge = 0.15, DodgePerKill = 0.001, DodgePerHurt = 0.02, MaxDodge = 0.4 },
	Skill = {
		IconAssetId = "rbxassetid://76977329700702",
		Cooldown = 16,
		Range = 40,
		Radius = 10,
		Duration = 6,
		DamagePerSecond = 20,
		SpreadRange = 12,
	},
	Ultimate = {
		IconAssetId = "rbxassetid://137048347572291",
		Cooldown = 70,
		Range = 35,
		Duration = 4,
		Weaken = 0.4,
		BossWeaken = 0.2,
		DamagePerSecond = 30, -- alan yerinde kalır, Duration boyunca içindekilere (Ekin)
	},
}

return config
