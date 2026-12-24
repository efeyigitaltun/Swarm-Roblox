--!strict
-- Simple Domain User (Common): Interval sn'de bir çemberine giren düşmanları keser.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_simple_domain_user",
	DisplayNameKey = "Soul.SimpleDomainUser.Name",
	DescriptionKey = "Soul.SimpleDomainUser.Desc",
	ModelName = "SimpleDomainUser",
	IconAssetId = "rbxassetid://136893806642755",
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
	Passive = { Interval = 6, Range = 8, Damage = 20 },
}

return config
