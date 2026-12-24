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
	-- 1. seviye Soul'un kendi statı, sonraki her seviye üstüne eklenir (Ekin: sadece stat).
	Tiers = {
		{},
		{ Damage = 0.012, MaxHealth = 3 },
		{ Damage = 0.012, MaxHealth = 3 },
		{ Damage = 0.012, MaxHealth = 3 },
		{ Damage = 0.012, MaxHealth = 3 },
	},
	ShardCostPerTier = { 0, 3, 6, 10, 15 },
	Passive = { Kills = 80, Range = 30, Radius = 10, Damage = 40, Heal = 3 },
}

return config
