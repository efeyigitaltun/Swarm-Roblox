--!strict
-- The Black Swordsman (Legendary): canı azaldıkça hızlanır; dev kılıçla biçer, lanetli zırhla ölmez.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_black_swordsman",
	DisplayNameKey = "Soul.BlackSwordsman.Name",
	DescriptionKey = "Soul.BlackSwordsman.Desc",
	ModelName = "BlackSwordsman",
	IconAssetId = "rbxassetid://93094865815172",
	Rarity = "Legendary",
	-- 1. seviye Soul'un kendi statı, sonraki her seviye üstüne eklenir (Ekin: sadece stat).
	Tiers = {
		{ LifeSteal = 0.0025 },
		{ Damage = 0.025, MaxHealth = 5 },
		{ Damage = 0.025, MaxHealth = 5 },
		{ Damage = 0.025, MaxHealth = 5 },
		{ Damage = 0.025, MaxHealth = 5 },
	},
	ShardCostPerTier = { 0, 15, 15, 30, 45 },
	Passive = { MaxAttackSpeed = 0.3 },
	Skill = {
		IconAssetId = "rbxassetid://122078925425949",
		Cooldown = 13,
		Range = 25,
		Angle = 180,
		Damage = 180,
		Push = 8,
	},
	Ultimate = {
		IconAssetId = "rbxassetid://101158989087540",
		Cooldown = 80,
		Duration = 10,
		DamageBonus = 0.6,
		HealthCost = 0.2,
	},
}

return config
