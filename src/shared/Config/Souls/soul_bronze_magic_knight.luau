--!strict
-- Bronze Magic Knight (Common): sıradaki darbeyi engelleyen küre; harcanınca Interval sn sonra yenisi oluşur.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_bronze_magic_knight",
	DisplayNameKey = "Soul.BronzeMagicKnight.Name",
	DescriptionKey = "Soul.BronzeMagicKnight.Desc",
	ModelName = "BronzeMagicKnight",
	IconAssetId = "rbxassetid://96008724544330",
	Rarity = "Common",
	-- 1. seviye Soul'un kendi statı, sonraki her seviye üstüne eklenir (Ekin: sadece stat).
	Tiers = {
		{},
		{ DamageReduction = 0.005, MaxHealth = 2 },
		{ DamageReduction = 0.005, MaxHealth = 2 },
		{ DamageReduction = 0.005, MaxHealth = 2 },
		{ DamageReduction = 0.005, MaxHealth = 2 },
	},
	ShardCostPerTier = { 0, 3, 6, 10, 15 },
	Passive = { Interval = 25 },
}

return config
