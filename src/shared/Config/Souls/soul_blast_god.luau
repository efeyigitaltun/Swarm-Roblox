--!strict
-- Blast God (Rare): yürüdükçe sıradaki vuruşu patlar; Q havaya fırlayıp inerek patlatır (Ekin: havadayken hafifçe yön verilir).
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_blast_god",
	DisplayNameKey = "Soul.BlastGod.Name",
	DescriptionKey = "Soul.BlastGod.Desc",
	ModelName = "BlastGod",
	IconAssetId = "rbxassetid://95627890865216",
	Rarity = "Rare",
	-- 1. seviye Soul'un kendi statı, sonraki her seviye üstüne eklenir (Ekin: sadece stat).
	Tiers = {
		{},
		{ Damage = 0.015, MaxHealth = 3 },
		{ Damage = 0.015, MaxHealth = 3 },
		{ Damage = 0.015, MaxHealth = 3 },
		{ Damage = 0.015, MaxHealth = 3 },
	},
	ShardCostPerTier = { 0, 4, 8, 14, 20 },
	Passive = { WalkDistance = 40, Radius = 6, Damage = 20 },
	Skill = {
		IconAssetId = "rbxassetid://96939647357396",
		Cooldown = 20,
		CastTime = 0.8,
		LeapHeight = 20,
		AirSpeed = 14,
		Range = 25,
		Damage = 70,
		Push = 8,
		Protection = 0.5,
	},
}

return config
