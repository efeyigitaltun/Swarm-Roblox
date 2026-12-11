--!strict
-- F1-6 pasif kart: hasar +%8. Nadirlik çarpanı (Progression.RarityBonusMultiplier) bu değeri çarpar.
-- Değerler plan F1-6'nın başlangıç değeridir, dengeyi Kişi 2 ayarlar.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.PassiveCardConfig = {
	Id = "passive_damage",
	DisplayNameKey = "Passive.Damage.Name",
	DescriptionKey = "Passive.Damage.Desc",
	IconAssetId = "rbxassetid://0",
	StatPerLevel = { Damage = 0.08 },
}

return config
