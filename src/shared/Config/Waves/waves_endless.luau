--!strict
-- Endless Night'ın mob tablosu (Config/EndlessNight WaveSet). Zamanlar Endless Night başından sn.
-- Güç artışı dalga sayısıyla Config/EndlessNight'tan gelir; burada sadece hangi moblar ne sıklıkla.
-- Başlangıç değerleri, Kişi 2 haritaya göre ayarlar.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WaveSetConfig = {
	Id = "waves_endless",
	Waves = {
		{
			StartTime = 0,
			EndTime = 86400,
			SpawnsPerSecond = 12,
			MaxAlive = 110,
			Mobs = { { MobId = "mob_slime", Weight = 3 }, { MobId = "mob_dasher", Weight = 1 } },
		},
		{
			StartTime = 60,
			EndTime = 86400,
			SpawnsPerSecond = 3,
			MaxAlive = 40,
			Mobs = { { MobId = "mob_dasher", Weight = 1 } },
		},
	},
}

return config
