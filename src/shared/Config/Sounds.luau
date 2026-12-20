--!strict
-- Arayüz sesleri (Efe'nin paketi). Sadece istemcide çalınır (client/Util/Sfx); oyun mantığını etkilemez.
-- Sesler oyunun sahibi olan Hidora Games grubuna yüklüdür: kişisel hesaptan yüklenen ses oyunda çalmaz.
-- Id boşsa ("") o ses sessizce atlanır. Silah ve savaş sesleri bu dosyada değildir.
--   Volume          dosyaların kendi yüksekliği farklı, burada dengelenir (0..10)
--   MinInterval     sn; aynı ses bundan sık çalmaz (kalabalıkta üst üste binmesin)
--   Voices          aynı anda en fazla kaç kopya (varsayılan 1; dolunca en eskisi baştan başlar)
--   PitchVariance   her çalışta hız 1 ± bu kadar rastgele (tekrar eden sesler tekdüze olmasın)
--   ReplacesClick   aynı basışta bu ses çaldıysa ayrıca düğme tıklaması çalmaz
local Types = require(script.Parent.Parent.Types)

local settings: Types.SoundSettings = {
	MasterVolume = 0.6,

	Sounds = {
		-- Genel arayüz
		ButtonClick = { Id = "", Volume = 0.8, Voices = 2 }, -- Düğme Tıklama
		ButtonHover = { Id = "", Volume = 0.6, MinInterval = 0.05, Voices = 2 }, -- Düğme Üstüne Gelme (PC)
		PanelOpen = { Id = "", Volume = 0.8, ReplacesClick = true }, -- Panelaçılma
		PanelClose = { Id = "", Volume = 0.8, ReplacesClick = true }, -- PanelKapanma
		Error = { Id = "", Volume = 1, MinInterval = 0.2 }, -- Hata-Yetersiz Altın
		Notification = { Id = "", Volume = 0.8, MinInterval = 0.2 }, -- Bildirim Toast

		-- Kart ekranı
		LevelUp = { Id = "", Volume = 0.9, MinInterval = 0.5 }, -- levelup
		CardPick = { Id = "", Volume = 0.7, ReplacesClick = true }, -- kartseçme
		CardReroll = { Id = "", Volume = 0.8, ReplacesClick = true }, -- reroll
		CardBanish = { Id = "", Volume = 0.8, ReplacesClick = true }, -- banish

		-- Run
		XpPickup = { Id = "", Volume = 0.5, MinInterval = 0.07, Voices = 3, PitchVariance = 0.08 }, -- XP Toplama
		-- Altın neredeyse her öldürmede gelir: seyrek ve kısık.
		GoldPickup = { Id = "", Volume = 0.4, MinInterval = 1.5, PitchVariance = 0.05 }, -- altıntoplama
		RoundStart = { Id = "", Volume = 0.7, MinInterval = 2 }, -- raund başlama
		BossAlarm = { Id = "", Volume = 0.7, MinInterval = 2 }, -- boss alarm
		Death = { Id = "", Volume = 0.8 }, -- deathsound
		Revive = { Id = "", Volume = 0.8 }, -- revivesound
		Victory = { Id = "", Volume = 0.8 }, -- victory
		Defeat = { Id = "", Volume = 0.8 }, -- lose
		HurtMale1 = { Id = "", Volume = 0.6 }, -- hasaryeme1
		HurtMale2 = { Id = "", Volume = 0.45 }, -- hasaryeme2
		HurtMale3 = { Id = "", Volume = 0.55 }, -- hasaryeme3
		HurtMale4 = { Id = "", Volume = 0.6 }, -- hasaryeme4
		HurtFemale1 = { Id = "", Volume = 0.6 }, -- kadınhasaryeme
		HurtFemale2 = { Id = "", Volume = 0.5 }, -- kadınhasaryeme2
		HurtFemale3 = { Id = "", Volume = 0.6 }, -- kadınhasaryeme3
		HurtFemale4 = { Id = "", Volume = 0.5 }, -- kadınhasaryeme4

		-- Lobi
		ChestOpen = { Id = "", Volume = 0.7 }, -- chestopen
		ChestOpenRare = { Id = "", Volume = 0.7 }, -- chestopenrare
		ChestOpenMythic = { Id = "", Volume = 0.7 }, -- mythicchest open
		SoulRoll = { Id = "", Volume = 0.8 }, -- Soul Çekme (Dönüş)
		SoulRare = { Id = "", Volume = 0.9 }, -- soulrare
		SoulMythic = { Id = "", Volume = 0.8 }, -- soulmythic
		EquipItem = { Id = "", Volume = 0.8 }, -- Ekipman Kuşanma
		EquipArmor = { Id = "", Volume = 1 }, -- armorkuşanma
		EquipmentUpgrade = { Id = "", Volume = 0.8 }, -- ekipmangeliştirme
		TreeUnlock = { Id = "", Volume = 1 }, -- Yetenek Ağacı Düğümü
		PurchaseSuccess = { Id = "", Volume = 0.8 }, -- satınalmabaşarılı
		DailyReward = { Id = "", Volume = 1 }, -- günlüködülalma
	},

	-- Açılan sandıkların en yükseğinin nadirliği -> ses (listede olmayan: ChestOpen).
	ChestSounds = {
		Rare = "ChestOpenRare",
		Epic = "ChestOpenRare",
		Legendary = "ChestOpenRare",
		Mythic = "ChestOpenMythic",
	},
	-- Çekilen Soul'ların en yükseğinin nadirliği -> dönüşten SoulRevealDelay sn sonra çalan ses
	-- (listede olmayan: sadece dönüş sesi).
	SoulSounds = {
		Rare = "SoulRare",
		Epic = "SoulRare",
		Legendary = "SoulRare",
		Mythic = "SoulMythic",
	},
	SoulRevealDelay = 0.6,
	-- Ekipman yuvası -> kuşanma sesi (listede olmayan: EquipItem).
	EquipSounds = {
		Head = "EquipArmor",
		Body = "EquipArmor",
		Hands = "EquipArmor",
		Feet = "EquipArmor",
	},
	-- Oyuncu hasar yiyince bu listeden rastgele biri. Roblox oyuncunun cinsiyetini vermez; herkes aynı
	-- seti duyar ("Male" ya da "Female").
	HurtVoice = "Male",
	HurtVoices = {
		Male = { "HurtMale1", "HurtMale2", "HurtMale3", "HurtMale4" },
		Female = { "HurtFemale1", "HurtFemale2", "HurtFemale3", "HurtFemale4" },
	},
	HurtMinInterval = 0.6,
}

return settings
