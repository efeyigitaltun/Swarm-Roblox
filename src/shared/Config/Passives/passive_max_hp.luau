--!strict
-- F1-6 pasif kart: max can +%10 (taban 100 can -> +10). Nadirlik çarpanı (Progression.RarityBonusMultiplier) bu değeri çarpar.
-- Değerler plan F1-6'nın başlangıç değeridir, dengeyi Kişi 2 ayarlar.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.PassiveCardConfig = {
	Id = "passive_max_hp",
	DisplayNameKey = "Passive.MaxHp.Name",
	DescriptionKey = "Passive.MaxHp.Desc",
	IconAssetId = "rbxassetid://0",
	StatPerLevel = { MaxHealth = 10 },
}

return config
