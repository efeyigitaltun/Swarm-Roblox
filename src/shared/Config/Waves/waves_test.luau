--!strict
-- Test dalgası: hızla 150 moba çıkar ve orada kalır. F1-2 testi ve prototip için.
-- Gerçek harita dalgalarını Kişi 2 kendi waves_<harita> dosyasında yazar.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WaveSetConfig = {
	Id = "waves_test",
	-- Run akışı testi için: 3. dakikada ara boss, 6. dakikada ana boss (ölünce run kazanılır).
	Bosses = {
		{ Time = 180, BossId = "boss_stone_golem" },
		{ Time = 360, BossId = "boss_ancient_golem" },
	},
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
