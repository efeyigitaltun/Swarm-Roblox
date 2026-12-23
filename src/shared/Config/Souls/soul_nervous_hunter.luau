--!strict
-- Nervous Hunter (Common): canı Threshold'un altındayken kaçınma ve hız.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_nervous_hunter",
	DisplayNameKey = "Soul.NervousHunter.Name",
	DescriptionKey = "Soul.NervousHunter.Desc",
	ModelName = "NervousHunter",
	IconAssetId = "rbxassetid://75028371293833",
	Rarity = "Common",
	-- 1. seviye Soul'un kendi statı, sonraki her seviye üstüne eklenir (Ekin: sadece stat).
	Tiers = {
		{},
		{ MoveSpeed = 0.01, MaxHealth = 2 },
		{ MoveSpeed = 0.01, MaxHealth = 2 },
		{ MoveSpeed = 0.01, MaxHealth = 2 },
		{ MoveSpeed = 0.01, MaxHealth = 2 },
	},
	ShardCostPerTier = { 0, 3, 6, 10, 15 },
	Passive = { Threshold = 0.5, DodgeChance = 0.15, MoveSpeed = 0.12 },
}

return config
