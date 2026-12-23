--!strict
-- Blood Fiend (Uncommon): her Kills öldürmede yakındaki düşmana kan çekici iner.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_blood_fiend",
	DisplayNameKey = "Soul.BloodFiend.Name",
	DescriptionKey = "Soul.BloodFiend.Desc",
	ModelName = "BloodFiend",
	IconAssetId = "rbxassetid://133403468386410",
	Rarity = "Uncommon",
	Tiers = { {} },
	ShardCostPerTier = { 0 },
	Passive = { Kills = 100, Range = 30, Radius = 10, Damage = 30, Heal = 3 },
}

return config
