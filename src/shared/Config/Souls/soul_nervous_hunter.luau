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
	Tiers = { {} },
	ShardCostPerTier = { 0 },
	Passive = { Threshold = 0.5, DodgeChance = 0.12, MoveSpeed = 0.1 },
}

return config
