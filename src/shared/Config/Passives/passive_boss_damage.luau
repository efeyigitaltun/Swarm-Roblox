--!strict
-- F2-6 Boss hasarı: her kart bosslara +%10 hasar; tavan +%100.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.PassiveCardConfig = {
	Id = "passive_boss_damage",
	DisplayNameKey = "Passive.GiantSlayer.Name",
	DescriptionKey = "Passive.GiantSlayer.Desc",
	IconAssetId = "rbxassetid://0",
	StatPerLevel = { BossDamage = 0.1 },
}

return config
