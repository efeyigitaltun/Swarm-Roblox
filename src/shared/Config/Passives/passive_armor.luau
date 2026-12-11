--!strict
-- F1-6 pasif kart: zırh: alınan hasar -%4 (tavan %50, StatRules). Nadirlik çarpanı (Progression.RarityBonusMultiplier) bu değeri çarpar.
-- Değerler plan F1-6'nın başlangıç değeridir, dengeyi Kişi 2 ayarlar.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.PassiveCardConfig = {
	Id = "passive_armor",
	DisplayNameKey = "Passive.Armor.Name",
	DescriptionKey = "Passive.Armor.Desc",
	IconAssetId = "rbxassetid://0",
	StatPerLevel = { DamageReduction = 0.04 },
}

return config
