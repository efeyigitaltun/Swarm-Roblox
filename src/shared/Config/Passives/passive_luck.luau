--!strict
-- F2-6 Şans: her kart +0.15 Luck (kartlarda nadir çıkma olasılığı); tavan 3.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.PassiveCardConfig = {
	Id = "passive_luck",
	DisplayNameKey = "Passive.Fortune.Name",
	DescriptionKey = "Passive.Fortune.Desc",
	IconAssetId = "rbxassetid://0",
	StatPerLevel = { Luck = 0.15 },
}

return config
