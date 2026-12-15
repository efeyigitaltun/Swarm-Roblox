--!strict
-- F2-6 Alan: her kart +%8 silah alanı (yarıçap ve genişlik); tavan +%200.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.PassiveCardConfig = {
	Id = "passive_area",
	DisplayNameKey = "Passive.Expanse.Name",
	DescriptionKey = "Passive.Expanse.Desc",
	IconAssetId = "rbxassetid://0",
	StatPerLevel = { Area = 0.08 },
}

return config
