--!strict
-- ÖRNEK pasif kart: hareket ve saldırı hızı. weapon_kunai'nin evrim kartı.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.PassiveCardConfig = {
	Id = "passive_swift_feet",
	DisplayNameKey = "Passive.SwiftFeet.Name",
	DescriptionKey = "Passive.SwiftFeet.Desc",
	IconAssetId = "rbxassetid://0",
	MaxLevel = 5,
	StatPerLevel = { MoveSpeed = 0.06, AttackSpeed = 0.04 },
}

return config
