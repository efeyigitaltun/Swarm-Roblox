--!strict
-- Bronze Magic Knight (Common): sıradaki darbeyi engelleyen küre; harcanınca Interval sn sonra yenisi oluşur.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_bronze_magic_knight",
	DisplayNameKey = "Soul.BronzeMagicKnight.Name",
	DescriptionKey = "Soul.BronzeMagicKnight.Desc",
	ModelName = "BronzeMagicKnight",
	IconAssetId = "rbxassetid://96008724544330",
	Rarity = "Common",
	Tiers = { {} },
	ShardCostPerTier = { 0 },
	Passive = { Interval = 30 },
}

return config
