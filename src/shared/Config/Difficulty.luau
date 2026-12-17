--!strict
-- Zorluk modları (iş planı F2-8). Sıra önemli: ilk mod baştan açıktır, bir modu zaferle (ana boss)
-- bitirmek sıradakini açar. Id'ler profile yazılır, ASLA değişmez.
-- Çarpanlar Normal'e göre; oyuncu sayısı çarpanlarıyla (Swarm.PlayerScaling) çarpılır.
-- Değerler başlangıç değeridir, dengeyi Kişi 2 ayarlar. Ekin: Normal ve üstü ~%5 kolaylaştırıldı.
-- Bosslar mob çarpanlarını almaz: BossHealth (yoksa MobHealth), BossDamage (yoksa MobDamage) ve BossCooldown (saldırı bekleme süresi).
-- Hard/Insane'de bossu zorlaştıran hasardan çok desendir (Hard/Insane fazları boss dosyalarında DifficultyOverrides).
local Types = require(script.Parent.Parent.Types)

local settings: Types.DifficultySettings = {
	Modes = {
		{ Id = "Easy", NameKey = "Difficulty.Easy.Name", MobHealth = 0.45, MobDamage = 0.4, Gold = 0.8, Chests = 1 },
		{
			Id = "Normal",
			NameKey = "Difficulty.Normal.Name",
			MobHealth = 0.95,
			MobDamage = 0.95,
			BossDamage = 0.95,
			Gold = 1,
			Chests = 1,
		},
		{
			Id = "Hard",
			NameKey = "Difficulty.Hard.Name",
			MobHealth = 1.5,
			BossHealth = 1.2, -- Ekin: Hard'da boss canı çok fazlaydı
			MobDamage = 1.3,
			BossDamage = 1.15,
			BossCooldown = 0.85,
			Gold = 1.5,
			Chests = 1.5,
		},
		{
			Id = "Insane",
			NameKey = "Difficulty.Insane.Name",
			MobHealth = 2.35,
			BossHealth = 1.9,
			MobDamage = 1.9,
			BossDamage = 1.35,
			BossCooldown = 0.75,
			Gold = 2.2,
			Chests = 2,
		},
	},
}

return settings
