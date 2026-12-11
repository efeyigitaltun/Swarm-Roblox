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
		{ Id = "quest_kills_300", Kind = "Kills", Target = 300, Reward = { Gold = 150 } },
		{ Id = "quest_kills_1000", Kind = "Kills", Target = 1000, Reward = { Gold = 300 } },
		{ Id = "quest_runs_2", Kind = "Runs", Target = 2, Reward = { Gold = 200 } },
		{ Id = "quest_minutes_10", Kind = "RunMinutes", Target = 10, Reward = { RollTickets = 1 } },
		{ Id = "quest_chests_3", Kind = "OpenChests", Target = 3, Reward = { Gold = 150 } },
		{ Id = "quest_rolls_3", Kind = "SoulRolls", Target = 3, Reward = { Chests = { chest_common = 2 } } },
	},
}

return settings
