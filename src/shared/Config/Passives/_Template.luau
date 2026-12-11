--!strict
-- ŞABLON: yeni pasif kart için kopyalayın, adını kartın ID'si yapın (passive_xxx.luau).
-- Pasif kartlar sadece veridir; stat sistemi (F1-8) StatPerLevel x seviye kadar bonus ekler.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.PassiveCardConfig = {
	Id = "passive_template",
	DisplayNameKey = "Passive.Template.Name",
	DescriptionKey = "Passive.Template.Desc",
	IconAssetId = "rbxassetid://0",
	-- MaxLevel = 5, -- isteğe bağlı; yazılmazsa seviye sınırı yok (statların tavanı StatRules'ta)
	StatPerLevel = { Damage = 0.1 },
}

return config
