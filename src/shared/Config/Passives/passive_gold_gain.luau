--!strict
-- F2-6 Altın kazancı: her kart run sonu altınına +%8; tavan +%100.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.PassiveCardConfig = {
	Id = "passive_gold_gain",
	DisplayNameKey = "Passive.Greed.Name",
	DescriptionKey = "Passive.Greed.Desc",
	IconAssetId = "rbxassetid://0",
	StatPerLevel = { GoldGain = 0.08 },
}

return config
