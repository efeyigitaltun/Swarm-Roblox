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
	-- 1. seviye Soul'un kendi statı, sonraki her seviye üstüne eklenir (Ekin: sadece stat).
	Tiers = {
		{ DodgeChance = 0.06 },
		{ DamageReduction = 0.006, MaxHealth = 3 },
		{ DamageReduction = 0.006, MaxHealth = 3 },
		{ DamageReduction = 0.006, MaxHealth = 3 },
		{ DamageReduction = 0.006, MaxHealth = 3 },
	},
	ShardCostPerTier = { 0, 3, 6, 10, 15 },
	Passive = { BossDamageReduction = 0.15 },
}

return config
