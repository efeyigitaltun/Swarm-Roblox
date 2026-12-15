--!strict
-- F2-6 Hasar yansıtma: hasar alınca StatRules.ReflectRadius içindeki düşmanlar alınan hasarın %25'i (kart başına) kadar hasar alır; tavan %200.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.PassiveCardConfig = {
	Id = "passive_damage_reflect",
	DisplayNameKey = "Passive.Thorns.Name",
	DescriptionKey = "Passive.Thorns.Desc",
	IconAssetId = "rbxassetid://0",
	StatPerLevel = { DamageReflect = 0.25 },
}

return config
