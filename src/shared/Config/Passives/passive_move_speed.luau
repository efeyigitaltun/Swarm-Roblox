--!strict
-- F1-6 pasif kart: hareket hızı +%5 (tavan +%80, StatRules). Nadirlik çarpanı (Progression.RarityBonusMultiplier) bu değeri çarpar.
-- Değerler plan F1-6'nın başlangıç değeridir, dengeyi Kişi 2 ayarlar.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.PassiveCardConfig = {
	Id = "passive_move_speed",
	DisplayNameKey = "Passive.MoveSpeed.Name",
	DescriptionKey = "Passive.MoveSpeed.Desc",
	IconAssetId = "rbxassetid://0",
	StatPerLevel = { MoveSpeed = 0.05 },
}

return config
