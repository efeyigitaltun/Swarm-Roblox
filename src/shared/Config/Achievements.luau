--!strict
-- Başarımlar (iş planı F4-3). Kişi 2 buraya satır ekleyince oyunda çalışır; kod değişmez.
-- Değerler başlangıç değeridir.
--   Id: "ach_..." (profilde tutulur, yayınlandıktan sonra değişmez)
--   NameKey: görünen ad (Localization/Strings/Achievements). Açıklama türden gelir ("Defeat {0} enemies").
--   Kind: ilerlemenin türü (hepsi hesap ömrü boyunca):
--     Kills (run'da takımın öldürdüğü mob), Runs (biten run), RunMinutes (run süresi, dk),
--     OpenChests (açılan chest), SoulRolls (Soul roll), Victories (ana bossu yenilen run),
--     EndlessWave (Endless Night'ta ulaşılan en yüksek dalga), SoulsOwned (sahip olunan farklı Soul),
--     DifficultiesCleared (bitirilen zorluk modu)
--   Target: hedef; Reward: altın, roll bileti, chest (günlük görevlerle aynı biçim).
local Types = require(script.Parent.Parent.Types)

local settings: Types.AchievementSettings = {
	Achievements = {
		{
			Id = "ach_kills_1000",
			NameKey = "Achievement.Kills1000.Name",
			Kind = "Kills",
			Target = 1000,
			Reward = { Gold = 300 },
		},
		{
			Id = "ach_kills_25000",
			NameKey = "Achievement.Kills25000.Name",
			Kind = "Kills",
			Target = 25000,
			Reward = { RollTickets = 2 },
		},
		{
			Id = "ach_kills_250000",
			NameKey = "Achievement.Kills250000.Name",
			Kind = "Kills",
			Target = 250000,
			Reward = { Gold = 25000 },
		},
		{
			Id = "ach_runs_10",
			NameKey = "Achievement.Runs10.Name",
			Kind = "Runs",
			Target = 10,
			Reward = { Gold = 300 },
		},
		{
			Id = "ach_minutes_120",
			NameKey = "Achievement.Minutes120.Name",
			Kind = "RunMinutes",
			Target = 120,
			Reward = { Chests = { chest_rare = 2 } },
		},
		{
			Id = "ach_victory_1",
			NameKey = "Achievement.Victory1.Name",
			Kind = "Victories",
			Target = 1,
			Reward = { RollTickets = 1 },
		},
		{
			Id = "ach_victory_10",
			NameKey = "Achievement.Victory10.Name",
			Kind = "Victories",
			Target = 10,
			Reward = { Chests = { chest_epic = 1 } },
		},
		{
			Id = "ach_victory_100",
			NameKey = "Achievement.Victory100.Name",
			Kind = "Victories",
			Target = 100,
			Reward = { Chests = { chest_mythic = 1 } },
		},
		{
			Id = "ach_difficulty_4",
			NameKey = "Achievement.Difficulty4.Name",
			Kind = "DifficultiesCleared",
			Target = 4,
			Reward = { Chests = { chest_legendary = 1 } },
		},
		{
			Id = "ach_endless_10",
			NameKey = "Achievement.Endless10.Name",
			Kind = "EndlessWave",
			Target = 10,
			Reward = { Gold = 500 },
		},
		{
			Id = "ach_endless_30",
			NameKey = "Achievement.Endless30.Name",
			Kind = "EndlessWave",
			Target = 30,
			Reward = { RollTickets = 3 },
		},
		{
			Id = "ach_chests_50",
			NameKey = "Achievement.Chests50.Name",
			Kind = "OpenChests",
			Target = 50,
			Reward = { Gold = 400 },
		},
		{
			Id = "ach_rolls_50",
			NameKey = "Achievement.Rolls50.Name",
			Kind = "SoulRolls",
			Target = 50,
			Reward = { Chests = { chest_rare = 2 } },
		},
		{
			Id = "ach_souls_3",
			NameKey = "Achievement.Souls3.Name",
			Kind = "SoulsOwned",
			Target = 3,
			Reward = { Gold = 500 },
		},
		{
			Id = "ach_souls_25",
			NameKey = "Achievement.Souls25.Name",
			Kind = "SoulsOwned",
			Target = 25,
			Reward = { Chests = { chest_legendary = 3 } },
		},
	},
}

return settings
