--!strict
-- Greatest Psychic (Common): Interval sn'de bir yakındaki düşmanları yavaşlatır.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_greatest_psychic",
	DisplayNameKey = "Soul.GreatestPsychic.Name",
	DescriptionKey = "Soul.GreatestPsychic.Desc",
	ModelName = "GreatestPsychic",
	IconAssetId = "rbxassetid://130925540715296",
	Rarity = "Common",
	-- 1. seviye Soul'un kendi statı, sonraki her seviye üstüne eklenir (Ekin: sadece stat).
	Tiers = {
		{},
		{ Area = 0.01, MaxHealth = 2 },
		{ Area = 0.01, MaxHealth = 2 },
		{ Area = 0.01, MaxHealth = 2 },
		{ Area = 0.01, MaxHealth = 2 },
	},
	ShardCostPerTier = { 0, 3, 6, 10, 15 },
	Passive = { Interval = 9, Range = 12, Slow = 0.4, Duration = 2 },
}

return config
