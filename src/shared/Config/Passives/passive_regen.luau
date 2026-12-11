--!strict
-- F1-6 pasif kart: can yenileme +0.5/sn. Nadirlik çarpanı (Progression.RarityBonusMultiplier) bu değeri çarpar.
-- Değerler plan F1-6'nın başlangıç değeridir, dengeyi Kişi 2 ayarlar.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.PassiveCardConfig = {
	Id = "passive_regen",
	DisplayNameKey = "Passive.Regen.Name",
	DescriptionKey = "Passive.Regen.Desc",
	IconAssetId = "rbxassetid://0",
	StatPerLevel = { HealthRegen = 0.5 },
}

return config
