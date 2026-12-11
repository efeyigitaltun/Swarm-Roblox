--!strict
-- Run sonu chest'leri (iş planı F3-4). Sayılar başlangıç değeridir, dengeyi Kişi 2 ayarlar.
-- Bir run'da kazanılan chest = (Sources toplamı) x zorluk çarpanı (Config/Difficulty Chests),
-- en yakın tam sayıya yuvarlanır. Her chest'in tipi Types ağırlıklarından ayrı ayrı çekilir.
-- Chest'ler profile yazılır ve lobide açılır (açma: F3-5).
local Types = require(script.Parent.Parent.Types)

local settings: Types.ChestSettings = {
	Sources = {
		RunEnd = 1, -- run bitince (yenilgide de) run'daki herkese
		MidBoss = 2, -- ara boss ölünce o an run'da (hayatta) olan herkese
		MainBoss = 3, -- ana boss ölünce o an run'da (hayatta) olan herkese
	},
	-- Weight'ler oransaldır; gösterilen yüzde Progression/Chests.Odds ile hesaplanır.
	Types = {
		chest_common = { Id = "chest_common", Rarity = "Common", Weight = 70 },
		chest_rare = { Id = "chest_rare", Rarity = "Rare", Weight = 22 },
		chest_epic = { Id = "chest_epic", Rarity = "Epic", Weight = 7 },
		chest_legendary = { Id = "chest_legendary", Rarity = "Legendary", Weight = 1 },
	},
}

return settings
