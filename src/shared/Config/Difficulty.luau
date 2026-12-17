--!strict
-- Zorluk modları (iş planı F2-8). Sıra önemli: ilk mod baştan açıktır, bir modu zaferle (ana boss)
-- bitirmek sıradakini açar. Id'ler profile yazılır, ASLA değişmez.
-- Çarpanlar Normal'e göre; oyuncu sayısı çarpanlarıyla (Swarm.PlayerScaling) çarpılır.
-- Değerler başlangıç değeridir, dengeyi Kişi 2 ayarlar.
-- Bosslar mob hasar çarpanını almaz: BossDamage (yoksa MobDamage) ve BossCooldown (saldırı bekleme süresi).
-- Hard/Insane'de bossu zorlaştıran hasardan çok desendir (Hard/Insane fazları boss dosyalarında DifficultyOverrides).
local Types = require(script.Parent.Parent.Types)

local settings: Types.DifficultySettings = {
	Modes = {
		{ Id = "Easy", NameKey = "Difficulty.Easy.Name", MobHealth = 0.45, MobDamage = 0.4, Gold = 0.8, Chests = 1 },
		{ Id = "Normal", NameKey = "Difficulty.Normal.Name", MobHealth = 1, MobDamage = 1, Gold = 1, Chests = 1 },
		{
			Id = "Hard",
			NameKey = "Difficulty.Hard.Name",
			MobHealth = 1.6,
			MobDamage = 1.4,
			BossDamage = 1.2,
			BossCooldown = 0.85,
			Gold = 1.5,
			Chests = 1.5,
		},
		{
			Id = "Insane",
			NameKey = "Difficulty.Insane.Name",
			MobHealth = 2.5,
			MobDamage = 2,
			BossDamage = 1.4,
			BossCooldown = 0.75,
			Gold = 2.2,
			Chests = 2,
		},
	},
}

return settings
