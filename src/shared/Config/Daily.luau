--!strict
-- Günlük ödül ve görevler (iş planı F3-10). Değerler başlangıç değeridir, dengeyi Kişi 2 ayarlar.
-- Gün sunucunun UTC saatine göre sayılır (os.time / 86400); istemcinin saati hiç kullanılmaz,
-- bu yüzden cihaz saatini değiştirmek bir şey kazandırmaz.
local Types = require(script.Parent.Parent.Types)

local settings: Types.DailySettings = {
	-- Giriş serisi: her gün bir kez alınır. Bir gün kaçırılırsa seri 1'e döner. Seri listeden uzunsa
	-- liste baştan döner (8. gün = 1. günün ödülü).
	LoginRewards = {
		{ Gold = 100 },
		{ Gold = 150 },
		{ RollTickets = 1 },
		{ Gold = 250 },
		{ Chests = { chest_rare = 1 } },
		{ Gold = 400 },
		{ RollTickets = 2, Chests = { chest_epic = 1 } },
	},
	QuestsPerDay = 3,
	-- Her gün havuzdan QuestsPerDay tane farklı görev çekilir (oyuncu ve gün tohumuyla).
	-- Kind: Kills (run'da takımın öldürdüğü mob), Runs (biten run), RunMinutes (run süresi, dk),
	-- OpenChests (açılan chest), SoulRolls (Soul roll adedi).
	Quests = {
		{ Id = "quest_kills_3000", Kind = "Kills", Target = 3000, Reward = { Gold = 500 } },
		{ Id = "quest_kills_8000", Kind = "Kills", Target = 8000, Reward = { Gold = 1000 } },
		{ Id = "quest_runs_3", Kind = "Runs", Target = 3, Reward = { Gold = 500 } },
		{ Id = "quest_minutes_10", Kind = "RunMinutes", Target = 10, Reward = { RollTickets = 1 } },
		{ Id = "quest_chests_10", Kind = "OpenChests", Target = 10, Reward = { Gold = 400 } },
		{ Id = "quest_rolls_2", Kind = "SoulRolls", Target = 2, Reward = { Chests = { chest_rare = 2 } } },
	},
}

return settings
