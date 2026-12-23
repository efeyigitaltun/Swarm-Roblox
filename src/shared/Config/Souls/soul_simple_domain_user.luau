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
	Tiers = { {} },
	ShardCostPerTier = { 0 },
	Passive = { Interval = 7, Range = 8, Damage = 15 },
}

return config
