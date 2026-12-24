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
	-- 1. seviye Soul'un kendi statı, sonraki her seviye üstüne eklenir (Ekin: sadece stat).
	Tiers = {
		{ DodgeChance = 0.06, MoveSpeed = 0.1 },
		{ MoveSpeed = 0.01, MaxHealth = 2 },
		{ MoveSpeed = 0.01, MaxHealth = 2 },
		{ MoveSpeed = 0.01, MaxHealth = 2 },
		{ MoveSpeed = 0.01, MaxHealth = 2 },
	},
	ShardCostPerTier = { 0, 3, 6, 10, 15 },
}

return config
