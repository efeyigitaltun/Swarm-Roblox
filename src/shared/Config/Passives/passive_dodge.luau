--!strict
-- F2-6 Kaçınma: her kart +%3 ihtimalle gelen hasar boşa çıkar; tavan %30.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.PassiveCardConfig = {
	Id = "passive_dodge",
	DisplayNameKey = "Passive.Evasion.Name",
	DescriptionKey = "Passive.Evasion.Desc",
	IconAssetId = "rbxassetid://0",
	StatPerLevel = { DodgeChance = 0.03 },
}

return config
