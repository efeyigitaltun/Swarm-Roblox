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
	Tiers = { {} },
	ShardCostPerTier = { 0 },
	Passive = { Protection = 2 },
}

return config
