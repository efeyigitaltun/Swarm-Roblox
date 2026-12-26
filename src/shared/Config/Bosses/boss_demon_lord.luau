--!strict
-- F2-2 ana boss: Demon Lord (can yenileyen). Değerler Ekin'in onayıyla.
-- Can yenileme takımı birlikte saldırmaya zorlar: son 3 sn'deki hasar oyuncu başına 100'ü geçerse yenileme
-- 5 sn durur, 50'nin altındaysa iki kat hızlanır, arada normal yeniler. Bir fazda en fazla canın %15'i
-- geri kazanılır (yavaş vuran takım da sonunda öldürür).
-- Doğuşta kükreme: tüm oyunculara 2 sn sersemletme (Ekin).
-- 1. faz: kan dalgası, kan dikenleri (3 halka), çağırma, kırbaç saplaması (3 ince çizgi). %50'de karşı saldırı.
-- 2. faz: hız x1.25, bekleme x0.75, yenileme x1.5; dokunaç alanı, kan atılması, kan dalgası, 5 halka diken, çağırma,
-- kırbaç mızrağı (tek kalın çizgi).
-- Dikenler 0,5 sn sersemletir; Demon Lord hemen sersemleyen en yakın oyuncuya atılır (Ekin).
-- Hard: diken halkaları 4 / 6. Insane: 6 / 8, çağırma iki katı, 1. faz bekleme x0,8. Hasar ve bekleme zorluk çarpanlarıyla (Config/Difficulty).
local Types = require(script.Parent.Parent.Parent.Types)

-- Sıra önceliktir: menzildeki ve beklemesi dolmuş ilk saldırı yapılır.
local PHASES: { Types.BossPhase } = {
	{
		HealthPercent = 1,
		MoveSpeedMultiplier = 1,
		EnterAttack = "entry_roar", -- doğuşta bir kez
		Attacks = { "blood_wave", "blood_spikes", "summon", "whip_lash" },
	},
	{
		HealthPercent = 0.5,
		MoveSpeedMultiplier = 1.25,
		CooldownMultiplier = 0.75,
		RegenMultiplier = 2, -- Ekin: 1.5 -> 2
		EnterAttack = "counter",
		EnterInvulnerable = 3, -- faza girerken 3 sn hasar almaz (karşı saldırı uyarısını kapsar)
		EnterHealTo = 0.75, -- Ekin: bu 3 sn içinde can %50'den %75'e dolar
		-- Seçim en uzun süredir bekleyene göre (BossRunner); eşitlikte bu liste sırası.
		Attacks = { "summon", "tentacles", "blood_dash", "blood_spikes_p2", "blood_wave", "whip_spear" },
	},
}

-- Insane: 1. faz skilleri ayrıca x0,8 bekleme (Ekin: faz 1'de kayda değer hızlansın); 2. faz diğer bosslar gibi.
local INSANE_PHASES: { Types.BossPhase } = table.clone(PHASES)
INSANE_PHASES[1] = table.clone(PHASES[1])
INSANE_PHASES[1].CooldownMultiplier = 0.8

local config: Types.BossConfig = {
	Id = "boss_demon_lord",
	DisplayNameKey = "Boss.DemonLord.Name",
	ModelName = "DemonLord",
	Kind = "MainBoss",
	MaxHealth = 30000, -- Ekin: 12000 -> 30000 (ara bosstan çabuk ölüyordu)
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
		-- Ekin: dikene basan Stun sn sersemler, boss FollowUp ile sersemleyen en yakın oyuncuya atılır.
		{
			Id = "blood_spikes",
			Cooldown = 6, -- Ekin: 4.1 -> 6
			Damage = 24, -- Ekin: 33 -> 24 (Insane'de diken + atılma 95 canı tek komboda bitiriyordu)
			Range = 60,
			Telegraph = 1.0,
			Width = 6,
			Count = 3,
			Stun = 0.5, -- Ekin: 1 -> 0.5 (atılmadan önce kaçacak an kalsın)
			FollowUp = "spike_pounce",
			ContactGrace = 1, -- diken vurunca atılma başlayana kadar temas hasarı yok
		},
		{
			Id = "blood_spikes_p2",
			Cooldown = 6, -- Ekin: 4.1 -> 6
			Damage = 24, -- Ekin: 33 -> 24 (Insane'de diken + atılma 95 canı tek komboda bitiriyordu)
			Range = 60,
			Telegraph = 1.0,
			Width = 6,
			Count = 5,
			Stun = 0.5, -- Ekin: 1 -> 0.5 (atılmadan önce kaçacak an kalsın)
			FollowUp = "spike_pounce",
			ContactGrace = 1, -- diken vurunca atılma başlayana kadar temas hasarı yok
		},
		-- Dikenden sonra sersemleyene atılma (fazın listesinde değil, sadece FollowUp). Range = atılma yolu.
		{
			Id = "spike_pounce",
			Cooldown = 0,
			Damage = 16, -- Ekin: 30 -> 16
			Range = 50,
			Telegraph = 0.8, -- Ekin: 0.6 -> 0.8
			Shape = "Line",
			Width = 8,
			DashSpeed = 90,
			ContactGrace = 1, -- atılırken ve bitince 1 sn temas hasarı yok (kombonun üstüne binmesin)
		},
		-- Doğuşta kükreme: uzaklığa bakmadan tüm oyunculara Stun sn sersemletme, hasar yok. Width = uyarı halkası.
		{ Id = "entry_roar", Cooldown = 0, Damage = 0, Range = 999, Telegraph = 0.6, Width = 14, Stun = 2 },
		-- Ekin: kırbaç saplaması. 1. faz: önüne Count ince çizgi (aralarında Angle derece), her çizgi Range boyunda
		-- Width genişliğinde, delici (çizgideki herkes, oyuncu başına bir kez).
		{
			Id = "whip_lash",
			Cooldown = 7,
			Damage = 30,
			Range = 45,
			Telegraph = 1.0,
			Shape = "Line",
			Width = 3,
			Count = 3,
			Angle = 15,
		},
		-- 2. faz: kırbaçlar birleşir, tek kalın çizgi.
		{ Id = "whip_spear", Cooldown = 7, Damage = 45, Range = 50, Telegraph = 0.9, Shape = "Line", Width = 10 },
		-- Yere vurur: 18 yarıçaplı halkadakilere 25 hasar + 0,8 sn sersemletme, sonra 15 Tiny + 3 Bloated Spider çağırır.
		{
			Id = "summon",
			Cooldown = 9.75,
			Damage = 25,
			Range = 60,
			Telegraph = 1.2,
			Shape = "Circle",
			Width = 18,
			Stun = 0.8,
			Count = 1, -- çağırma katı (sunucudaki SUMMONS sayıları bununla çarpılır)
			Recovery = 0.8, -- vuruştan sonra 0,8 sn yeni saldırı yok: sersemleyen oyuncu sonraki saldırıdan kaçabilsin
		},
		-- %50'de bir kez: karşı saldırı.
		{ Id = "counter", Cooldown = 0, Damage = 75, Range = 33, Telegraph = 1.8, Shape = "Circle" },
		-- 2. faz: sırttan dokunaçlar, 4 sn boyunca 0.5 sn'de bir 10 hasar (Ekin: 12 -> 10); boss 0.6 hızla kovalar, alan onunla gider.
		{
			Id = "tentacles",
			Cooldown = 9,
			Damage = 10, -- vuruş başına
			Range = 42, -- Ekin: alan 50 -> 42
			Telegraph = 1.5, -- Ekin: uyarı 1 -> 1.5 sn
			Shape = "Circle",
			Hits = 8,
			HitInterval = 0.5,
			MoveMultiplier = 0.6, -- dokunaçlar sırtından çıkar: boss kovalar (Ekin: 0.5 -> 0.7 -> 0.6), alan onunla gider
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
	},
	Phases = PHASES,
	-- Taban can 30000 Hard ve Insane içindir. Ekin: Easy ve Normal'de can kısılır ki güçsüz oyuncuyu zorlamasın
	-- (Easy 8100, Normal 21375; Ekin: 5400 ve 17100 çabuk ölüyordu). Hard ve Insane: diken halkaları 1. fazda 4, 2. fazda 6.
	DifficultyOverrides = {
		Easy = { HealthMultiplier = 0.6 },
		Normal = { HealthMultiplier = 0.75 },
		Hard = {
			Attacks = { blood_spikes = { Count = 4 }, blood_spikes_p2 = { Count = 6 } },
		},
		-- Insane (Ekin): dikenler 6 / 8, çağırma iki katı (30 Tiny + 6 Bloated), 1. faz daha sık.
		Insane = {
			Attacks = { blood_spikes = { Count = 6 }, blood_spikes_p2 = { Count = 8 }, summon = { Count = 2 } },
			Phases = INSANE_PHASES,
		},
	},
}

return config
