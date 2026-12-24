--!strict
-- The Mighty Bro (Uncommon): kendisi ve yakındaki takım arkadaşları daha çok vurur.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_mighty_bro",
	DisplayNameKey = "Soul.MightyBro.Name",
	DescriptionKey = "Soul.MightyBro.Desc",
	ModelName = "MightyBro",
	IconAssetId = "rbxassetid://95938517234642",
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
	Passive = { Range = 40, DamageBonus = 0.08 },
}

return config
