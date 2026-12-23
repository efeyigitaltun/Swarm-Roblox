--!strict
-- Test Subject 007 (Uncommon): bosslardan daha az hasar alır.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_test_subject_007",
	DisplayNameKey = "Soul.TestSubject007.Name",
	DescriptionKey = "Soul.TestSubject007.Desc",
	ModelName = "TestSubject007",
	IconAssetId = "rbxassetid://122140225534506",
	Rarity = "Uncommon",
	Tiers = { { DodgeChance = 0.05 } },
	ShardCostPerTier = { 0 },
	Passive = { BossDamageReduction = 0.1 },
}

return config
