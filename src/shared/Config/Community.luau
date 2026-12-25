--!strict
-- Ödül kodları ve topluluk (Roblox grubu) ödülü. Biletler satıldığı için bu ödüller seyrek ve küçük tutulur.
--
-- Kodların kendisi burada DEĞİL: depo herkese açık, buraya yazılan kod paylaşılmadan görülür. Kodlar
-- Creator Hub > oyun > Configs içinde, CodesConfigKey adlı JSON kaydındadır; oyunu yeniden yayınlamadan
-- eklenir ve kapatılır. Biçim ve adımlar: docs/odul-kodlari.md
local Types = require(script.Parent.Parent.Types)

local settings: Types.CommunitySettings = {
	GroupId = 191167851, -- Hidora Games
	-- Gruba üye olana bir kez. Roblox katılma ödülünün küçük tutulmasını öneriyor (gruptan çıkmak bedava).
	GroupReward = { RollTickets = 2, Chests = { chest_rare = 1 } },
	CodesConfigKey = "PromoCodes",
	MaxCodeLength = 20,
	-- Tek kodun verebileceği en fazla ödül (Chests: toplam adet). Aşan kod yanlış yazılmış sayılır, çalışmaz.
	MaxCodeReward = { Gold = 5000, RollTickets = 5, Chests = 3 },
}

return settings
