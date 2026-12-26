--!strict
-- Shadow Monarch (Mythic): ölen düşmanlar gölge asker olur; düşmanları ordusuna katar, bossu yanına çağırır.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_shadow_monarch",
	DisplayNameKey = "Soul.ShadowMonarch.Name",
	DescriptionKey = "Soul.ShadowMonarch.Desc",
	ModelName = "ShadowMonarch",
	IconAssetId = "rbxassetid://132614948544746",
	Rarity = "Mythic",
	-- 1. seviye Soul'un kendi statı, sonraki her seviye üstüne eklenir (Ekin: sadece stat).
	Tiers = {
		{},
		{ Damage = 0.03, MaxHealth = 6 },
		{ Damage = 0.03, MaxHealth = 6 },
		{ Damage = 0.03, MaxHealth = 6 },
		{ Damage = 0.03, MaxHealth = 6 },
	},
	ShardCostPerTier = { 0, 40, 40, 40, 40 },
	Passive = { RiseChance = 0.04, Allies = 5, Duration = 15, Damage = 15, AllyInterval = 1 },
	Skill = {
		IconAssetId = "rbxassetid://92717056340653",
		Cooldown = 14,
		Range = 50,
		Targets = 5,
		Duration = 5,
		Damage = 22.5,
		AllyInterval = 0.67,
	},
	Ultimate = {
		IconAssetId = "rbxassetid://119619452600203",
		Cooldown = 85,
		Duration = 15,
		Allies = 8,
		Damage = 15,
		AllyInterval = 1,
		BossDamage = 60,
		BossInterval = 2,
		BossRadius = 10,
		SceneTime = 1.5,
		SceneColor = Color3.fromRGB(150, 90, 255),
	},
}

return config
