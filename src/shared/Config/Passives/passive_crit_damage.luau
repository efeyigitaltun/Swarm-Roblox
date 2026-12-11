--!strict
-- F1-6 pasif kart: krit hasarı +%15. Nadirlik çarpanı (Progression.RarityBonusMultiplier) bu değeri çarpar.
-- Değerler plan F1-6'nın başlangıç değeridir, dengeyi Kişi 2 ayarlar.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.PassiveCardConfig = {
	Id = "passive_crit_damage",
	DisplayNameKey = "Passive.CritDamage.Name",
	DescriptionKey = "Passive.CritDamage.Desc",
	IconAssetId = "rbxassetid://0",
	StatPerLevel = { CritDamage = 0.15 },
}

return config
