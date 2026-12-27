--!strict
-- Flame Pillar (Epic): canı azaldıkça güçlenir; yanan iz bırakan atılma, önünde süren alev.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_flame_pillar",
	DisplayNameKey = "Soul.FlamePillar.Name",
	DescriptionKey = "Soul.FlamePillar.Desc",
	ModelName = "FlamePillar",
	IconAssetId = "rbxassetid://89642730862707",
	Rarity = "Epic",
	-- 1. seviye Soul'un kendi statı, sonraki her seviye üstüne eklenir (Ekin: sadece stat).
	Tiers = {
		{},
		{ Damage = 0.02, MaxHealth = 4 },
		{ Damage = 0.02, MaxHealth = 4 },
		{ Damage = 0.02, MaxHealth = 4 },
		{ Damage = 0.02, MaxHealth = 4 },
	},
	ShardCostPerTier = { 0, 5, 10, 20, 30 },
	Passive = { MaxDamageBonus = 0.25 },
	Skill = {
		IconAssetId = "rbxassetid://115644488992611",
		Cooldown = 12,
		Range = 37.5,
		Radius = 4,
		Damage = 80,
		TrailDuration = 3,
		BurnPerSecond = 10,
		Protection = 0.5,
	},
	Ultimate = {
		IconAssetId = "rbxassetid://116645899071649",
		Cooldown = 70,
		Range = 15,
		Width = 12,
		Duration = 8,
		DamagePerSecond = 40,
	},
}

return config
