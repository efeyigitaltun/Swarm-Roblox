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
	Tiers = { {} },
	ShardCostPerTier = { 0 },
	Passive = { Range = 25, DamageBonus = 0.15 },
}

return config
