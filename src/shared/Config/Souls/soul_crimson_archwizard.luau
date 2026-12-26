--!strict
-- Crimson Archwizard (Rare): Q hazır bekledikçe güçlenen dev patlama; büyü okurken yavaşlar.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_crimson_archwizard",
	DisplayNameKey = "Soul.CrimsonArchwizard.Name",
	DescriptionKey = "Soul.CrimsonArchwizard.Desc",
	ModelName = "CrimsonArchwizard",
	IconAssetId = "rbxassetid://112327639554924",
	Rarity = "Rare",
	-- 1. seviye Soul'un kendi statı, sonraki her seviye üstüne eklenir (Ekin: sadece stat).
	Tiers = {
		{},
		{ Area = 0.015, MaxHealth = 3 },
		{ Area = 0.015, MaxHealth = 3 },
		{ Area = 0.015, MaxHealth = 3 },
		{ Area = 0.015, MaxHealth = 3 },
	},
	ShardCostPerTier = { 0, 4, 8, 14, 20 },
	Passive = { ChargePerSecond = 0.02, MaxCharge = 0.6 },
	Skill = {
		IconAssetId = "rbxassetid://83856053698088",
		Cooldown = 40,
		CastTime = 2,
		SelfSlow = 0.5,
		Range = 40,
		Radius = 40,
		Damage = 250,
	},
}

return config
