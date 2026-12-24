--!strict
-- Soul roll (iş planı F3-1). Oranlar ve pity başlangıç değeridir, dengeyi Kişi 2 ayarlar.
-- Oyuncuya gösterilen yüzdeler bu tablodan hesaplanır (Progression/Gacha.Odds); toplamı 100 olur.
local Types = require(script.Parent.Parent.Types)

local settings: Types.GachaSettings = {
	DefaultBanner = "banner_standard",
	Banners = {
		banner_standard = {
			Id = "banner_standard",
			DisplayNameKey = "Gacha.Standard.Name",
			RarityWeights = { Common = 50, Uncommon = 27, Rare = 14, Epic = 6.5, Legendary = 2, Mythic = 0.5 },
			-- En geç 20 roll'da bir Epic veya üstü, 80 roll'da bir Legendary veya üstü, 250 roll'da bir Mythic
			-- (Ekin: Epic 10 -> 20, Mythic garantisi eklendi).
			Pity = {
				{ Rarity = "Epic", Every = 20 },
				{ Rarity = "Legendary", Every = 80 },
				{ Rarity = "Mythic", Every = 250 },
			},
			TicketCost = 1,
			GoldCost = 2000,
			MultiCount = 10,
		},
	},
	DuplicateShards = { Common = 1, Uncommon = 1, Rare = 2, Epic = 5, Legendary = 15, Mythic = 40 },
}

return settings
