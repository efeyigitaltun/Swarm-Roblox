--!strict
-- F2-6 Can çalma: her kart verilen hasarın %1'i kadar iyileşme; tavan %10, saniyede en fazla StatRules.LifeStealPerSecond.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.PassiveCardConfig = {
	Id = "passive_life_steal",
	DisplayNameKey = "Passive.Vampirism.Name",
	DescriptionKey = "Passive.Vampirism.Desc",
	IconAssetId = "rbxassetid://0",
	StatPerLevel = { LifeSteal = 0.01 },
}

return config
