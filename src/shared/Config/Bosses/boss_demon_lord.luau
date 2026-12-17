--!strict
-- F2-2 ana boss: Demon Lord (can yenileyen). Değerler Ekin'in onayıyla.
-- Can yenileme takımı birlikte saldırmaya zorlar: son 3 sn'deki hasar oyuncu başına 100'ü geçerse yenileme
-- 5 sn durur, 50'nin altındaysa iki kat hızlanır, arada normal yeniler. Bir fazda en fazla canın %15'i
-- geri kazanılır (yavaş vuran takım da sonunda öldürür).
-- 1. faz: kan dalgası, kan dikenleri (3 halka), çağırma. %50'de karşı saldırı.
-- 2. faz: hız x1.25, bekleme x0.75, yenileme x1.5; dokunaç alanı, kan atılması, kan dalgası, 5 halka diken, çağırma.
-- Hard: diken halkaları 4 / 6. Insane: Hard'dakiler + %25'te 3. faz "Kan Ayı": yenileme kapalı, karşı saldırı
-- yeniden, çağırmada 2 kat örümcek, 7 halka diken. Hasar ve bekleme zorluk çarpanlarıyla (Config/Difficulty).
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.BossConfig = {
	Id = "boss_demon_lord",
	DisplayNameKey = "Boss.DemonLord.Name",
	ModelName = "DemonLord",
	Kind = "MainBoss",
	MaxHealth = 12000,
	MoveSpeed = 11,
	ContactDamage = 25,
	HitboxRadius = 6,
	XpDrop = 150,
	GoldDrop = 100,
	ChestDrops = 3,
	Regen = {
		Rate = 0.002, -- saniyede canın %0.2'si
		FastMultiplier = 2,
		Window = 3,
		ThresholdPerPlayer = 100,
		PauseTime = 5,
		MaxPerPhase = 0.15,
	},
	Attacks = {
		-- Önündeki koniye dalga.
		{ Id = "blood_wave", Cooldown = 5.25, Damage = 39, Range = 25, Telegraph = 0.8, Shape = "Cone", Angle = 60 },
		-- Oyuncuların altında halkalar (Range = kullanma mesafesi; halka yarıçapı Width).
		{ Id = "blood_spikes", Cooldown = 4.1, Damage = 33, Range = 60, Telegraph = 1.0, Width = 6, Count = 3 },
		{ Id = "blood_spikes_p2", Cooldown = 4.1, Damage = 33, Range = 60, Telegraph = 1.0, Width = 6, Count = 5 },
		-- Yere vurur: 18 yarıçaplı halkadakilere 25 hasar + 0,8 sn sersemletme, sonra 6 Tiny + 1 Bloated Spider çağırır.
		{
			Id = "summon",
			Cooldown = 9.75,
			Damage = 25,
			Range = 60,
			Telegraph = 1.2,
			Shape = "Circle",
			Width = 18,
			Stun = 0.8,
			Recovery = 0.8, -- vuruştan sonra 0,8 sn yeni saldırı yok: sersemleyen oyuncu sonraki saldırıdan kaçabilsin
		},
		-- %50'de bir kez: karşı saldırı.
		{ Id = "counter", Cooldown = 0, Damage = 75, Range = 33, Telegraph = 1.8, Shape = "Circle" },
		-- 2. faz: sırttan dokunaçlar, 4 sn boyunca 0.5 sn'de bir 10 hasar (Ekin: 12 -> 10); boss 0.7 hızla kovalar, alan onunla gider.
		{
			Id = "tentacles",
			Cooldown = 9,
			Damage = 10, -- vuruş başına
			Range = 50,
			Telegraph = 1.0,
			Shape = "Circle",
			Hits = 8,
			HitInterval = 0.5,
			MoveMultiplier = 0.7, -- dokunaçlar sırtından çıkar: boss kovalar (Ekin: 0.5 -> 0.7), alan onunla gider
		},
		-- 2. faz: çok hızlı ileri atılma.
		{
			Id = "blood_dash",
			Cooldown = 5.6,
			Damage = 32,
			Range = 50,
			Telegraph = 0.8,
			Shape = "Line",
			Width = 8,
			DashSpeed = 90,
			Hits = 3, -- art arda üç atılma
			HitInterval = 0.5, -- sonraki atılmalardan önceki kısa uyarı
		},
		-- Insane 3. faz: 7 halka diken ve 2 kat örümcek çağırma (Count = çağrılan örümcek grubunun katı).
		{ Id = "blood_spikes_p3", Cooldown = 4.1, Damage = 33, Range = 60, Telegraph = 1.0, Width = 6, Count = 7 },
		{
			Id = "summon_p3",
			Cooldown = 9.75,
			Damage = 25,
			Range = 60,
			Telegraph = 1.2,
			Shape = "Circle",
			Width = 18,
			Stun = 0.8,
			Recovery = 0.8,
			Count = 2,
		},
	},
	-- Sıra önceliktir: menzildeki ve beklemesi dolmuş ilk saldırı yapılır.
	Phases = {
		{ HealthPercent = 1, MoveSpeedMultiplier = 1, Attacks = { "blood_wave", "blood_spikes", "summon" } },
		{
			HealthPercent = 0.5,
			MoveSpeedMultiplier = 1.25,
			CooldownMultiplier = 0.75,
			RegenMultiplier = 1.5,
			EnterAttack = "counter",
			EnterInvulnerable = 3, -- faza girerken 3 sn hasar almaz (karşı saldırı uyarısını kapsar)
			-- Seçim en uzun süredir bekleyene göre (BossRunner); eşitlikte bu liste sırası.
			Attacks = { "summon", "tentacles", "blood_dash", "blood_spikes_p2", "blood_wave" },
		},
	},
	DifficultyOverrides = {
		Hard = {
			Attacks = { blood_spikes = { Count = 4 }, blood_spikes_p2 = { Count = 6 } },
		},
		Insane = {
			Attacks = { blood_spikes = { Count = 4 }, blood_spikes_p2 = { Count = 6 } },
			Phases = {
				{ HealthPercent = 1, MoveSpeedMultiplier = 1, Attacks = { "blood_wave", "blood_spikes", "summon" } },
				{
					HealthPercent = 0.5,
					MoveSpeedMultiplier = 1.25,
					CooldownMultiplier = 0.75,
					RegenMultiplier = 1.5,
					EnterAttack = "counter",
					EnterInvulnerable = 3,
					Attacks = { "summon", "tentacles", "blood_dash", "blood_spikes_p2", "blood_wave" },
				},
				-- "Kan Ayı": yenileme kapalı (son kısım net bir yarış), girişte yeniden karşı saldırı.
				{
					HealthPercent = 0.25,
					MoveSpeedMultiplier = 1.25,
					CooldownMultiplier = 0.75,
					RegenMultiplier = 0,
					EnterAttack = "counter",
					EnterInvulnerable = 3,
					Attacks = { "summon_p3", "tentacles", "blood_dash", "blood_spikes_p3", "blood_wave" },
				},
			},
		},
	},
}

return config
