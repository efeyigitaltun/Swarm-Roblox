--!strict
-- F1-6 pasif kart: saldırı hızı +%6 (tavan +%150, StatRules). Nadirlik çarpanı (Progression.RarityBonusMultiplier) bu değeri çarpar.
-- Değerler plan F1-6'nın başlangıç değeridir, dengeyi Kişi 2 ayarlar.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.PassiveCardConfig = {
	Id = "passive_attack_speed",
	DisplayNameKey = "Passive.AttackSpeed.Name",
	DescriptionKey = "Passive.AttackSpeed.Desc",
	IconAssetId = "rbxassetid://0",
	StatPerLevel = { AttackSpeed = 0.06 },
}

return config
