--!strict
-- F1-6 pasif kart: krit şansı +%4 (tavan %100, StatRules). Nadirlik çarpanı (Progression.RarityBonusMultiplier) bu değeri çarpar.
-- Değerler plan F1-6'nın başlangıç değeridir, dengeyi Kişi 2 ayarlar.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.PassiveCardConfig = {
	Id = "passive_crit_chance",
	DisplayNameKey = "Passive.CritChance.Name",
	DescriptionKey = "Passive.CritChance.Desc",
	IconAssetId = "rbxassetid://0",
	StatPerLevel = { CritChance = 0.04 },
}

return config
