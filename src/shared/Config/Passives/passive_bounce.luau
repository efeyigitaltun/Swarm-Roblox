--!strict
-- F2-6 Mermi sekmesi: her kart mermili silahlara +1 sekme (nadirlik çarpmaz); tavan 3; ek sekme önceki vuruşun %30'u (StatRules.BounceDamageMultiplier).
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.PassiveCardConfig = {
	Id = "passive_bounce",
	DisplayNameKey = "Passive.Ricochet.Name",
	DescriptionKey = "Passive.Ricochet.Desc",
	IconAssetId = "rbxassetid://0",
	StatPerLevel = { Bounces = 1 },
}

return config
