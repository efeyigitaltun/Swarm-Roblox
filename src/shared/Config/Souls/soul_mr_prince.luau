--!strict
-- Mr. Prince (Epic): aşçı: takım arkadaşlarına yemek bırakır; yanan tekmeler.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_mr_prince",
	DisplayNameKey = "Soul.MrPrince.Name",
	DescriptionKey = "Soul.MrPrince.Desc",
	ModelName = "MrPrince",
	IconAssetId = "rbxassetid://81319814989512",
	Rarity = "Epic",
	-- 1. seviye Soul'un kendi statı, sonraki her seviye üstüne eklenir (Ekin: sadece stat).
	Tiers = {
		{},
		{ MoveSpeed = 0.015, MaxHealth = 4 },
		{ MoveSpeed = 0.015, MaxHealth = 4 },
		{ MoveSpeed = 0.015, MaxHealth = 4 },
		{ MoveSpeed = 0.015, MaxHealth = 4 },
	},
	ShardCostPerTier = { 0, 5, 10, 20, 30 },
	Passive = { Interval = 25, Heal = 10, PickupRange = 4, FoodDuration = 60 },
	Skill = {
		IconAssetId = "rbxassetid://81303742769317",
		Cooldown = 13,
		Range = 40,
		Hits = 2,
		Damage = 55,
		BurnPerSecond = 8,
		BurnDuration = 3,
	},
	Ultimate = {
		IconAssetId = "rbxassetid://75117129103118",
		Cooldown = 65,
		Duration = 12,
		MoveSpeed = 0.35,
		DamageReduction = 0.5,
		Radius = 6,
		DamagePerSecond = 25,
		TrailDuration = 2,
		Interval = 1,
		Range = 20,
		Damage = 40,
	},
}

return config
