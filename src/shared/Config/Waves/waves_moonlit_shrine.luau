--!strict
-- 2. harita (Moonlit Shrine) dalgaları. Başlangıç değerleri: dengeyi ve mob/boss seçimini Kişi 2 yapar
-- (yeni mob ve bosslar gelince buraya eklenir).
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WaveSetConfig = {
	Id = "waves_moonlit_shrine",
	Bosses = {
		{ Time = 180, BossId = "boss_stone_golem" },
		{ Time = 360, BossId = "boss_ancient_golem" },
	},
	Waves = {
		{
			StartTime = 0,
			EndTime = 3600,
			SpawnsPerSecond = 10,
			MaxAlive = 100,
			Mobs = { { MobId = "mob_slime", Weight = 2 }, { MobId = "mob_dasher", Weight = 1 } },
		},
		{
			StartTime = 60,
			EndTime = 3600,
			SpawnsPerSecond = 4,
			MaxAlive = 40,
			Mobs = { { MobId = "mob_dasher", Weight = 1 } },
		},
	},
}

return config
