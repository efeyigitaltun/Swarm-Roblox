--!strict
-- Sniper King (Common): uzaktaki (Range'den öte) düşmanlara fazla hasar.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_sniper_king",
	DisplayNameKey = "Soul.SniperKing.Name",
	DescriptionKey = "Soul.SniperKing.Desc",
	ModelName = "SniperKing",
	IconAssetId = "rbxassetid://107257492701730",
	Rarity = "Common",
	-- 1. seviye Soul'un kendi statı, sonraki her seviye üstüne eklenir (Ekin: sadece stat).
	Tiers = {
		{},
		{ Damage = 0.01, MaxHealth = 2 },
		{ Damage = 0.01, MaxHealth = 2 },
		{ Damage = 0.01, MaxHealth = 2 },
		{ Damage = 0.01, MaxHealth = 2 },
	},
	ShardCostPerTier = { 0, 3, 6, 10, 15 },
	Passive = { Range = 20, DamageBonus = 0.15 },
}

return config
