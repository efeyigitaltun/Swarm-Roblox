--!strict
-- Test dalgası: hızla 150 moba çıkar ve orada kalır. F1-2 testi ve prototip için.
-- Gerçek harita dalgalarını Kişi 2 kendi waves_<harita> dosyasında yazar.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WaveSetConfig = {
	Id = "waves_test",
	Waves = {
		{
			StartTime = 0,
			EndTime = 3600,
			SpawnsPerSecond = 12,
			MaxAlive = 120,
			Mobs = { { MobId = "mob_slime", Weight = 1 } },
		},
		{
			StartTime = 10,
			EndTime = 3600,
			SpawnsPerSecond = 3,
			MaxAlive = 30,
			Mobs = { { MobId = "mob_dasher", Weight = 1 } },
		},
	},
}

return config
