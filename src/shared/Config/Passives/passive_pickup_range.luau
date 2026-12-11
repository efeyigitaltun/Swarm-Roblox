--!strict
-- F1-6 pasif kart: toplama menzili +%15 (taban 8 stud -> +1.2; tavan +%300 = 32 stud). Nadirlik çarpanı (Progression.RarityBonusMultiplier) bu değeri çarpar.
-- Değerler plan F1-6'nın başlangıç değeridir, dengeyi Kişi 2 ayarlar.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.PassiveCardConfig = {
	Id = "passive_pickup_range",
	DisplayNameKey = "Passive.PickupRange.Name",
	DescriptionKey = "Passive.PickupRange.Desc",
	IconAssetId = "rbxassetid://0",
	StatPerLevel = { PickupRange = 1.2 },
}

return config
