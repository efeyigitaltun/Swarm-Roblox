--!strict
-- F1-6 pasif kart: XP +%6. Nadirlik çarpanı (Progression.RarityBonusMultiplier) bu değeri çarpar.
-- Değerler plan F1-6'nın başlangıç değeridir, dengeyi Kişi 2 ayarlar.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.PassiveCardConfig = {
	Id = "passive_xp_gain",
	DisplayNameKey = "Passive.XpGain.Name",
	DescriptionKey = "Passive.XpGain.Desc",
	IconAssetId = "rbxassetid://0",
	StatPerLevel = { XpGain = 0.06 },
}

return config
