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
			MaxAlive = 90, -- F1-7 mobları eklenince toplam 150 (Config.Swarm.MaxMobs) kalsın diye 120 -> 90
			Mobs = { { MobId = "mob_slime", Weight = 1 } },
		},
		{
			StartTime = 10,
			EndTime = 3600,
			SpawnsPerSecond = 3,
			MaxAlive = 30,
			Mobs = { { MobId = "mob_dasher", Weight = 1 } },
		},
		-- F1-7 mobları (test için; gerçek dağılım F1-8 dalga tablosunda).
		{
			StartTime = 5,
			EndTime = 3600,
			SpawnsPerSecond = 6,
			MaxAlive = 20,
			Mobs = { { MobId = "mob_tiny_spider", Weight = 1 } },
		},
		{
			StartTime = 15,
			EndTime = 3600,
			SpawnsPerSecond = 1,
			MaxAlive = 10,
			Mobs = {
				{ MobId = "mob_giant_demon", Weight = 1 },
				{ MobId = "mob_cannon_demon", Weight = 2 },
				{ MobId = "mob_bloated_spider", Weight = 2 },
			},
		},
	},
}

return config
