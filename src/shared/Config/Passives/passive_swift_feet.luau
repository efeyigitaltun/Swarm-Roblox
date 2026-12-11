--!strict
-- Kombo pasif kart (Ekin'in eklemesi): hareket hızı ve saldırı hızını birlikte artırır.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.PassiveCardConfig = {
	Id = "passive_swift_feet",
	DisplayNameKey = "Passive.SwiftFeet.Name",
	DescriptionKey = "Passive.SwiftFeet.Desc",
	IconAssetId = "rbxassetid://0",
	StatPerLevel = { MoveSpeed = 0.06, AttackSpeed = 0.04 },
}

return config
