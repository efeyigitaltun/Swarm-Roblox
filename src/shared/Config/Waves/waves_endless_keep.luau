--!strict
-- Endless Keep (1. harita) dalgaları: kademeli run, hızlı deneme için şimdilik 6 dakika. Moblar sırayla eklenir:
-- Tiny Spider -> az Cannon Demon -> Bloated Spider -> Giant Demon. Ara boss 3. dk, Hard/Insane'de ikinci ara boss
-- 4:30, ana boss 6. dk
-- (ana boss gelince dalgalar durur: Config.Swarm.MainBossStopsWaves; sonrası Endless Night, waves_endless).
-- Ana dalgalar (W) ekrandaki mob sayısını kademeli artırır; kısa ek dalgalar (S) yoğun anlar yaratır;
-- 2:51-3:00 ve 5:51-6:00 arası doğuş yoktur (boss öncesi nefes). Aynı anda açık dalgaların MaxAlive
-- toplamı 150'yi (Config.Swarm.MaxMobs) aşmaz. Cannon Demon'lar ayrı dalgalardadır (C): uzakta durup
-- uzun yaşadıkları için ortak MaxAlive'ı doldurup örümceklerin doğuşunu kesiyorlardı.
-- Doğuş hızları ilk sürümün 1,2 katından başlayıp son dalgada 1,5 katına çıkar; 3:36'dan sonraki dalgalar
-- bunun üstüne ×1,2 (güçlü oyuncu geç oyunda ekranı boşaltmasın diye; MaxAlive aynı). Giant Demon geç
-- dalgalarda ~%40 daha seyrek (Ekin: ağırlık 5/7/8 -> 3/4/5).
-- Değerler 1 oyuncu içindir; oyuncu sayısı çarpanları Config.Swarm.PlayerScaling'de.
--
-- 10 DAKİKAYA DÖNÜŞ (asıl hedef süre): bütün zamanları (StartTime, EndTime, Bosses.Time) 10/6 ile çarpın,
-- HealthPerMinute = 0.18, DamagePerMinute = 0.05 yapın. Doğuş hızları, MaxAlive ve ağırlıklar aynı kalır.
-- XP eğrisi (Config/Progression) ve mob XP'leri zaten 10 dakikaya göre ayarlıdır.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WaveSetConfig = {
	Id = "waves_endless_keep",
	-- Dakikaya göre mob güçlenmesi: 6. dakikada can ×2.8, hasar ×1.5 (bosslar hariç). Taban canlar düşük
	-- kalır (ilk dakika kolay), geç oyunda moblar dayanıklılaşır.
	HealthPerMinute = 1.8 / 6,
	DamagePerMinute = 0.5 / 6,
	Bosses = {
		{ Time = 180, BossId = "boss_upper_moon_warrior" }, -- ara boss (F2-1)
		-- İkinci ara boss sadece Hard, Insane ve Nightmare'de; doğuş kuralları Upper Moon ile aynı (Ekin).
		{ Time = 270, BossId = "boss_crescent_moon_demon", Difficulties = { "Hard", "Insane", "Nightmare" } },
		{ Time = 360, BossId = "boss_demon_lord" }, -- ana boss (F2-2, ölünce run kazanılır)
	},
	Waves = {
		-- W1 0:00-0:27 ısınma: sadece örümcek sürüleri (~35 ekranda).
		{
			StartTime = 0,
			EndTime = 27,
			SpawnsPerSecond = 6,
			MaxAlive = 35,
			Mobs = { { MobId = "mob_tiny_spider", Weight = 1 } },
		},
		-- W2 0:27-1:12 (~45).
		{
			StartTime = 27,
			EndTime = 72,
			SpawnsPerSecond = 7.3,
			MaxAlive = 45,
			Mobs = { { MobId = "mob_tiny_spider", Weight = 1 } },
		},
		-- C1 0:27-2:06: az Cannon Demon başlar (en fazla 4).
		{
			StartTime = 27,
			EndTime = 126,
			SpawnsPerSecond = 0.3, -- Ekin: Cannon Demon %25 seyrek (0.4)
			MaxAlive = 4,
			Mobs = { { MobId = "mob_cannon_demon", Weight = 1 } },
		},
		-- S1 0:54-1:06: örümcek sürüsü baskını (+30).
		{
			StartTime = 54,
			EndTime = 66,
			SpawnsPerSecond = 10,
			MaxAlive = 30,
			Mobs = { { MobId = "mob_tiny_spider", Weight = 1 } },
		},
		-- W3 1:12-2:06: Bloated Spider girer (~70).
		{
			StartTime = 72,
			EndTime = 126,
			SpawnsPerSecond = 8.9,
			MaxAlive = 70,
			Mobs = {
				{ MobId = "mob_tiny_spider", Weight = 78 },
				{ MobId = "mob_bloated_spider", Weight = 20 },
			},
		},
		-- S2 1:48-1:54: Bloated hücumu (+13).
		{
			StartTime = 108,
			EndTime = 114,
			SpawnsPerSecond = 2.6,
			MaxAlive = 13,
			Mobs = { { MobId = "mob_bloated_spider", Weight = 1 } },
		},
		-- W4 2:06-2:51 (~85).
		{
			StartTime = 126,
			EndTime = 171,
			SpawnsPerSecond = 10.5,
			MaxAlive = 85,
			Mobs = {
				{ MobId = "mob_tiny_spider", Weight = 76 },
				{ MobId = "mob_bloated_spider", Weight = 22 },
			},
		},
		-- C2 2:06-2:51 (en fazla 5).
		{
			StartTime = 126,
			EndTime = 171,
			SpawnsPerSecond = 0.38, -- Ekin: Cannon Demon %25 seyrek (0.5)
			MaxAlive = 5,
			Mobs = { { MobId = "mob_cannon_demon", Weight = 1 } },
		},
		-- S3 2:33-2:39: top yağmuru (+4 Cannon).
		{
			StartTime = 153,
			EndTime = 159,
			SpawnsPerSecond = 1, -- Ekin: Cannon Demon %25 seyrek (1.3)
			MaxAlive = 4,
			Mobs = { { MobId = "mob_cannon_demon", Weight = 1 } },
		},
		-- 2:51-3:00 doğuş yok. W5 3:00-3:36 (~95): W4 ile W6 arası. Ara boss sırasındaki hafifletme sadece
		-- Config.Swarm.MidBossSpawnSlowdown (Ekin: özel hafif dalga kalktı).
		{
			StartTime = 180,
			EndTime = 216,
			SpawnsPerSecond = 12,
			MaxAlive = 95,
			Mobs = {
				{ MobId = "mob_tiny_spider", Weight = 85 },
				{ MobId = "mob_bloated_spider", Weight = 14 },
			},
		},
		-- C3 3:00-3:36 (en fazla 6).
		{
			StartTime = 180,
			EndTime = 216,
			SpawnsPerSecond = 0.5, -- Ekin: Cannon Demon %25 seyrek (0.7)
			MaxAlive = 6,
			Mobs = { { MobId = "mob_cannon_demon", Weight = 1 } },
		},
		-- C4 3:36-4:30: geç oyunda Cannon artar (en fazla 10).
		{
			StartTime = 216,
			EndTime = 270,
			SpawnsPerSecond = 1, -- Ekin: Cannon Demon %25 seyrek (1.3)
			MaxAlive = 10,
			Mobs = { { MobId = "mob_cannon_demon", Weight = 1 } },
		},
		-- W6 3:36-4:30: Giant Demon girer (~105).
		{
			StartTime = 216,
			EndTime = 270,
			SpawnsPerSecond = 15.1,
			MaxAlive = 105,
			Mobs = {
				{ MobId = "mob_tiny_spider", Weight = 70 },
				{ MobId = "mob_bloated_spider", Weight = 20 },
				{ MobId = "mob_giant_demon", Weight = 2 }, -- Ekin: Giant daha seyrek (3 -> 2)
			},
		},
		-- S4 4:12-4:21: 3 Giant + örümcek sürüsü.
		{
			StartTime = 252,
			EndTime = 261,
			SpawnsPerSecond = 0.7,
			MaxAlive = 1, -- Ekin: Giant Demon daha seyrek (3 -> 2 -> 1)
			Mobs = { { MobId = "mob_giant_demon", Weight = 1 } },
		},
		{
			StartTime = 252,
			EndTime = 261,
			SpawnsPerSecond = 10.3,
			MaxAlive = 30,
			Mobs = { { MobId = "mob_tiny_spider", Weight = 1 } },
		},
		-- W7 4:30-5:24 (~105).
		{
			StartTime = 270,
			EndTime = 324,
			SpawnsPerSecond = 17.4,
			MaxAlive = 105,
			Mobs = {
				{ MobId = "mob_tiny_spider", Weight = 68 },
				{ MobId = "mob_bloated_spider", Weight = 18 },
				{ MobId = "mob_giant_demon", Weight = 2 }, -- Ekin: Giant daha seyrek (4 -> 2)
			},
		},
		-- C5 4:30-5:51 (en fazla 15).
		{
			StartTime = 270,
			EndTime = 351,
			SpawnsPerSecond = 1.5, -- Ekin: Cannon Demon %25 seyrek (2)
			MaxAlive = 15,
			Mobs = { { MobId = "mob_cannon_demon", Weight = 1 } },
		},
		-- S5 5:06-5:18: yoğun an (+30, toplam 150).
		{
			StartTime = 306,
			EndTime = 318,
			SpawnsPerSecond = 17.8,
			MaxAlive = 30,
			Mobs = {
				{ MobId = "mob_tiny_spider", Weight = 66 },
				{ MobId = "mob_bloated_spider", Weight = 19 },
				{ MobId = "mob_giant_demon", Weight = 3 }, -- Ekin: Giant daha seyrek (5 -> 3)
			},
		},
		-- W8 5:24-5:51 zirve: toplam 150. 5:51-6:00 doğuş yok, sonra ana boss.
		{
			StartTime = 324,
			EndTime = 351,
			SpawnsPerSecond = 21.6,
			MaxAlive = 135,
			Mobs = {
				{ MobId = "mob_tiny_spider", Weight = 68 },
				{ MobId = "mob_bloated_spider", Weight = 18 },
				{ MobId = "mob_giant_demon", Weight = 2 }, -- Ekin: Giant daha seyrek (4 -> 2)
			},
		},
	},
}

return config
