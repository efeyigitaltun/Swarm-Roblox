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
	Tiers = { {} },
	ShardCostPerTier = { 0 },
	-- MaxDodge genel kaçınma tavanını (StatRules.Caps.DodgeChance) sadece bu Soul için aşar.
	Passive = { BaseDodge = 0.15, DodgePerKill = 0.005, DodgePerHurt = 0.02, MaxDodge = 0.5 },
	Skill = { Cooldown = 16, Range = 40, Radius = 10, Duration = 6, DamagePerSecond = 20, SpreadRange = 12 },
	Ultimate = { Cooldown = 70, Range = 35, Duration = 4, Weaken = 0.4, BossWeaken = 0.2 },
}

return config
