--!strict
-- Endless Keep (1. harita) dalgaları: 10 dakikalık kademeli run. Moblar sırayla eklenir:
-- Tiny Spider -> az Cannon Demon -> Bloated Spider -> Giant Demon. Ara boss 5. dk, ana boss 10. dk
-- (ana boss gelince dalgalar durur: Config.Swarm.MainBossStopsWaves; sonrası Endless Night, waves_endless).
-- Ana dalgalar (W) ekrandaki mob sayısını kademeli artırır; kısa ek dalgalar (S) yoğun anlar yaratır;
-- 4:45-5:00 ve 9:45-10:00 arası doğuş yoktur (boss öncesi nefes). Aynı anda açık dalgaların MaxAlive
-- toplamı 150'yi (Config.Swarm.MaxMobs) aşmaz. Değerler 1 oyuncu içindir; oyuncu sayısı çarpanları
-- Config.Swarm.PlayerScaling'de.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WaveSetConfig = {
	Id = "waves_endless_keep",
	-- Dakikaya göre mob güçlenmesi: 10. dakikada can ×2, hasar ×1.5 (bosslar hariç).
	HealthPerMinute = 0.10,
	DamagePerMinute = 0.05,
	Bosses = {
		{ Time = 300, BossId = "boss_stone_golem" }, -- ara boss
		{ Time = 600, BossId = "boss_ancient_golem" }, -- ana boss (ölünce run kazanılır)
	},
	Waves = {
		-- W1 0:00-0:45 ısınma: sadece örümcek sürüleri (~25 ekranda). İlk seviye (5 XP) 10-15 sn'de.
		{
			StartTime = 0,
			EndTime = 45,
			SpawnsPerSecond = 3,
			MaxAlive = 25,
			Mobs = { { MobId = "mob_tiny_spider", Weight = 1 } },
		},
		-- W2 0:45-2:00: az Cannon Demon başlar (~45).
		{
			StartTime = 45,
			EndTime = 120,
			SpawnsPerSecond = 4,
			MaxAlive = 45,
			Mobs = {
				{ MobId = "mob_tiny_spider", Weight = 85 },
				{ MobId = "mob_cannon_demon", Weight = 15 },
			},
		},
		-- S1 1:30-1:50: örümcek sürüsü baskını (+30).
		{
			StartTime = 90,
			EndTime = 110,
			SpawnsPerSecond = 8,
			MaxAlive = 30,
			Mobs = { { MobId = "mob_tiny_spider", Weight = 1 } },
		},
		-- W3 2:00-3:30: Bloated Spider girer (~70).
		{
			StartTime = 120,
			EndTime = 210,
			SpawnsPerSecond = 5,
			MaxAlive = 70,
			Mobs = {
				{ MobId = "mob_tiny_spider", Weight = 60 },
				{ MobId = "mob_bloated_spider", Weight = 25 },
				{ MobId = "mob_cannon_demon", Weight = 15 },
			},
		},
		-- S2 3:00-3:10: Bloated hücumu (+15).
		{
			StartTime = 180,
			EndTime = 190,
			SpawnsPerSecond = 2,
			MaxAlive = 15,
			Mobs = { { MobId = "mob_bloated_spider", Weight = 1 } },
		},
		-- W4 3:30-4:45 (~90).
		{
			StartTime = 210,
			EndTime = 285,
			SpawnsPerSecond = 6,
			MaxAlive = 90,
			Mobs = {
				{ MobId = "mob_tiny_spider", Weight = 50 },
				{ MobId = "mob_bloated_spider", Weight = 30 },
				{ MobId = "mob_cannon_demon", Weight = 20 },
			},
		},
		-- S3 4:15-4:25: top yağmuru (+8 Cannon).
		{
			StartTime = 255,
			EndTime = 265,
			SpawnsPerSecond = 1,
			MaxAlive = 8,
			Mobs = { { MobId = "mob_cannon_demon", Weight = 1 } },
		},
		-- 4:45-5:00 doğuş yok. W5 5:00-6:00 ara boss sırasında hafif kalabalık (~60).
		{
			StartTime = 300,
			EndTime = 360,
			SpawnsPerSecond = 4,
			MaxAlive = 60,
			Mobs = {
				{ MobId = "mob_tiny_spider", Weight = 70 },
				{ MobId = "mob_bloated_spider", Weight = 15 },
				{ MobId = "mob_cannon_demon", Weight = 15 },
			},
		},
		-- W6 6:00-7:30: Giant Demon girer (~110).
		{
			StartTime = 360,
			EndTime = 450,
			SpawnsPerSecond = 7,
			MaxAlive = 110,
			Mobs = {
				{ MobId = "mob_tiny_spider", Weight = 45 },
				{ MobId = "mob_bloated_spider", Weight = 25 },
				{ MobId = "mob_cannon_demon", Weight = 20 },
				{ MobId = "mob_giant_demon", Weight = 10 },
			},
		},
		-- S4 7:00-7:15: 4 Giant + örümcek sürüsü.
		{
			StartTime = 420,
			EndTime = 435,
			SpawnsPerSecond = 0.4,
			MaxAlive = 4,
			Mobs = { { MobId = "mob_giant_demon", Weight = 1 } },
		},
		{
			StartTime = 420,
			EndTime = 435,
			SpawnsPerSecond = 6,
			MaxAlive = 30,
			Mobs = { { MobId = "mob_tiny_spider", Weight = 1 } },
		},
		-- W7 7:30-9:00 (~120).
		{
			StartTime = 450,
			EndTime = 540,
			SpawnsPerSecond = 8,
			MaxAlive = 120,
			Mobs = {
				{ MobId = "mob_tiny_spider", Weight = 40 },
				{ MobId = "mob_bloated_spider", Weight = 25 },
				{ MobId = "mob_cannon_demon", Weight = 20 },
				{ MobId = "mob_giant_demon", Weight = 15 },
			},
		},
		-- S5 8:30-8:50: herkes birden gelir (+30, toplam 150).
		{
			StartTime = 510,
			EndTime = 530,
			SpawnsPerSecond = 10,
			MaxAlive = 30,
			Mobs = {
				{ MobId = "mob_tiny_spider", Weight = 40 },
				{ MobId = "mob_bloated_spider", Weight = 25 },
				{ MobId = "mob_cannon_demon", Weight = 20 },
				{ MobId = "mob_giant_demon", Weight = 15 },
			},
		},
		-- W8 9:00-9:45 zirve: tavan 150. 9:45-10:00 doğuş yok, sonra ana boss.
		{
			StartTime = 540,
			EndTime = 585,
			SpawnsPerSecond = 10,
			MaxAlive = 150,
			Mobs = {
				{ MobId = "mob_tiny_spider", Weight = 40 },
				{ MobId = "mob_bloated_spider", Weight = 25 },
				{ MobId = "mob_cannon_demon", Weight = 20 },
				{ MobId = "mob_giant_demon", Weight = 15 },
			},
		},
	},
}

return config
