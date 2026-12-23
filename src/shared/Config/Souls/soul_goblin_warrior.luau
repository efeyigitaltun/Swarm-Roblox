--!strict
-- Goblin Warrior (Common): pasifi sadece stat.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_goblin_warrior",
	DisplayNameKey = "Soul.GoblinWarrior.Name",
	DescriptionKey = "Soul.GoblinWarrior.Desc",
	ModelName = "GoblinWarrior",
	IconAssetId = "rbxassetid://129575224744356",
	Rarity = "Common",
	Tiers = { { DodgeChance = 0.05, MoveSpeed = 0.08 } },
	ShardCostPerTier = { 0 },
}

return config
