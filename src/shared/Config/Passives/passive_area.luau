--!strict
-- F2-6 Alan: her kart +%12 silah alanı (yarıçap ve genişlik); tavan +%100.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.PassiveCardConfig = {
	Id = "passive_area",
	DisplayNameKey = "Passive.Expanse.Name",
	DescriptionKey = "Passive.Expanse.Desc",
	IconAssetId = "rbxassetid://0",
	StatPerLevel = { Area = 0.12 }, -- Ekin: 0.05 neredeyse işlevsizdi; tavan +%100 (StatRules), 9 kartta dolar
}

return config
