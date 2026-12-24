--!strict
-- C-Class Hero (Common): öldürecek darbeden run'da bir kez 1 canla kurtulur (Protection: sonraki hasarsız sn).
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_c_class_hero",
	DisplayNameKey = "Soul.CClassHero.Name",
	DescriptionKey = "Soul.CClassHero.Desc",
	ModelName = "CClassHero",
	IconAssetId = "rbxassetid://76938480769964",
	Rarity = "Common",
	-- 1. seviye Soul'un kendi statı, sonraki her seviye üstüne eklenir (Ekin: sadece stat).
	Tiers = {
		{},
		{ Damage = 0.01, MaxHealth = 2 },
		{ Damage = 0.01, MaxHealth = 2 },
		{ Damage = 0.01, MaxHealth = 2 },
		{ Damage = 0.01, MaxHealth = 2 },
	},
	ShardCostPerTier = { 0, 3, 6, 10, 15 },
	Passive = { Protection = 3 },
}

return config
