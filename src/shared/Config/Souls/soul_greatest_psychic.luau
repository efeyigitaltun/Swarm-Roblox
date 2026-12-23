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
	Tiers = { {} },
	ShardCostPerTier = { 0 },
	Passive = { Interval = 12, Range = 12, Slow = 0.4, Duration = 2 },
}

return config
