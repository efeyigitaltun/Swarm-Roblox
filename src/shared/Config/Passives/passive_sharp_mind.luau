--!strict
-- ÖRNEK pasif kart: tüm silahların hasarı.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.PassiveCardConfig = {
	Id = "passive_sharp_mind",
	DisplayNameKey = "Passive.SharpMind.Name",
	DescriptionKey = "Passive.SharpMind.Desc",
	IconAssetId = "rbxassetid://0",
	MaxLevel = 5,
	StatPerLevel = { Damage = 0.08 },
}

return config
