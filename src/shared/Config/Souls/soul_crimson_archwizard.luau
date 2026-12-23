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
	Tiers = { {} },
	ShardCostPerTier = { 0 },
	Passive = { ChargePerSecond = 0.02, MaxCharge = 0.6 },
	Skill = { Cooldown = 60, CastTime = 2, SelfSlow = 0.5, Range = 40, Radius = 25, Damage = 250 },
}

return config
