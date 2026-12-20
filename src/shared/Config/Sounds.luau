--!strict
-- Arayüz sesleri (Efe'nin paketi). Sadece istemcide çalınır (client/Util/Sfx); oyun mantığını etkilemez.
-- Sesler oyunun sahibi olan Hidora Games grubuna yüklüdür: kişisel hesaptan yüklenen ses oyunda çalmaz.
-- Id boşsa ("") o ses sessizce atlanır. Silah ve savaş sesleri bu dosyada değildir.
--   Volume          dosyaların kendi yüksekliği farklı, burada dengelenir (0..10); tiz sesler (2 kHz üstü
--                   ağırlıklı) kulağa daha yüksek gelir, bilerek ~8 dB kısık tutulur
--   MinInterval     sn; aynı ses bundan sık çalmaz (kalabalıkta üst üste binmesin)
--   Voices          aynı anda en fazla kaç kopya (varsayılan 1; dolunca en eskisi baştan başlar)
--   PitchVariance   her çalışta hız 1 ± bu kadar rastgele (tekrar eden sesler tekdüze olmasın)
--   Speed           çalma hızı (1 = dosyanın kendisi; düşükse daha yavaş ve pes)
--   StartAt/EndAt   sn; dosyanın sadece bu aralığı çalar, sonu kısılarak biter
--   ReplacesClick   aynı basışta bu ses çaldıysa ayrıca düğme tıklaması çalmaz
local Types = require(script.Parent.Parent.Types)

local settings: Types.SoundSettings = {
	MasterVolume = 0.6,

	Sounds = {
		-- Genel arayüz
		ButtonClick = { Id = "rbxassetid://87308094499826", Volume = 0.35, Voices = 2 }, -- Düğme Tıklama
		ButtonHover = {
			Id = "rbxassetid://114541984971195",
			Volume = 0.25,
			Speed = 0.9,
			MinInterval = 0.05,
			Voices = 2,
		}, -- Düğme Üstüne Gelme (PC)
		PanelOpen = { Id = "rbxassetid://93774782096605", Volume = 1.2, ReplacesClick = true }, -- Panelaçılma
		PanelClose = { Id = "rbxassetid://121110060542548", Volume = 0.8, ReplacesClick = true }, -- PanelKapanma
		Error = { Id = "rbxassetid://115571036971630", Volume = 1, MinInterval = 0.2 }, -- Hata-Yetersiz Altın
		Notification = { Id = "rbxassetid://92220283991305", Volume = 0.8, MinInterval = 0.2 }, -- Bildirim Toast

		-- Kart ekranı
		LevelUp = { Id = "rbxassetid://121822190048935", Volume = 0.9, MinInterval = 0.5 }, -- levelup
		CardPick = { Id = "rbxassetid://94270253646198", Volume = 0.3, ReplacesClick = true }, -- kartseçme
		CardReroll = { Id = "rbxassetid://121489354395634", Volume = 0.6, ReplacesClick = true }, -- reroll
		CardBanish = { Id = "rbxassetid://137185960030485", Volume = 0.8, ReplacesClick = true }, -- banish

		-- Run
		XpPickup = {
			Id = "rbxassetid://108471773626241",
			Volume = 0.4, -- Efe: %20 kısıldı (0.5 -> 0.4)
			MinInterval = 0.07,
			Voices = 3,
			PitchVariance = 0.08,
		}, -- XP Toplama
		RoundStart = { Id = "rbxassetid://134382998595451", Volume = 0.7, MinInterval = 2 }, -- raund başlama
		BossAlarm = { Id = "rbxassetid://129241049035766", Volume = 0.7, MinInterval = 2 }, -- boss alarm
		Death = { Id = "rbxassetid://117363451346325", Volume = 0.8, StartAt = 0.5, EndAt = 3.2 }, -- deathsound (başı sessiz, sonu uzun)
		-- Efe: %20 kısıldı (1.6 -> 1.28); dosyanın başındaki sessizlik atlanır (geç geliyordu, StartAt tahmini)
		Revive = { Id = "rbxassetid://107760035034499", Volume = 1.28, StartAt = 0.3 }, -- revivesound
		Victory = { Id = "rbxassetid://138875179924603", Volume = 0.4 }, -- victory
		Defeat = { Id = "rbxassetid://123721824269821", Volume = 0.4 }, -- lose
		HurtMale1 = { Id = "rbxassetid://75386205231857", Volume = 0.6 }, -- hasaryeme1
		HurtMale2 = { Id = "rbxassetid://118024279004032", Volume = 0.45 }, -- hasaryeme2
		HurtMale3 = { Id = "rbxassetid://74728262635768", Volume = 0.55 }, -- hasaryeme3
		HurtMale4 = { Id = "rbxassetid://107912044730788", Volume = 0.6 }, -- hasaryeme4
		HurtFemale1 = { Id = "rbxassetid://127822642640956", Volume = 0.6 }, -- kadınhasaryeme
		HurtFemale2 = { Id = "rbxassetid://83118184734590", Volume = 0.5 }, -- kadınhasaryeme2
		HurtFemale3 = { Id = "rbxassetid://124092395428306", Volume = 0.6 }, -- kadınhasaryeme3
		HurtFemale4 = { Id = "rbxassetid://85191224273951", Volume = 0.5 }, -- kadınhasaryeme4

		-- Lobi
		ChestOpen = { Id = "rbxassetid://88971948707098", Volume = 0.7 }, -- chestopen
		ChestOpenRare = { Id = "rbxassetid://103496536325211", Volume = 0.3 }, -- chestopenrare
		ChestOpenMythic = { Id = "rbxassetid://98589232452364", Volume = 0.7 }, -- mythicchest open
		SoulRoll = { Id = "rbxassetid://116427590346373", Volume = 1 }, -- Soul Çekme (Dönüş)
		SoulRare = { Id = "rbxassetid://138462801460432", Volume = 0.35 }, -- soulrare
		SoulMythic = { Id = "rbxassetid://112465655734814", Volume = 0.8 }, -- soulmythic
		EquipItem = { Id = "rbxassetid://87368139555015", Volume = 0.32 }, -- Ekipman Kuşanma
		EquipArmor = { Id = "rbxassetid://100930679753853", Volume = 1 }, -- armorkuşanma
		EquipmentUpgrade = { Id = "rbxassetid://129119728732469", Volume = 0.32 }, -- ekipmangeliştirme
		TreeUnlock = { Id = "rbxassetid://80105743257810", Volume = 1 }, -- Yetenek Ağacı Düğümü
		PurchaseSuccess = { Id = "rbxassetid://105095616706898", Volume = 0.8 }, -- satınalmabaşarılı
		DailyReward = { Id = "rbxassetid://82936857136907", Volume = 0.4 }, -- günlüködülalma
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
	-- Oyuncu hasar yiyince kendi setinden rastgele bir ses. Seti Roblox karakterindeki parçaların katalog
	-- adları belirler (server AvatarVoiceService, HurtVoiceWords); ipucu yoksa HurtVoice.
	HurtVoice = "Male",
	HurtVoices = {
		Male = { "HurtMale1", "HurtMale2", "HurtMale3", "HurtMale4" },
		Female = { "HurtFemale1", "HurtFemale2", "HurtFemale3", "HurtFemale4" },
	},
	-- Set -> parça adında aranan kelimeler (tam kelime, küçük harf). Türkçeler Studio için: orada adlar
	-- Studio'nun dilinde gelir.
	HurtVoiceWords = {
		Male = { "man", "men", "boy", "boys", "male", "guy", "erkek", "erkeğin" },
		Female = { "woman", "women", "girl", "girls", "female", "lady", "kadın", "kız", "kızı" },
	},
	HurtMinInterval = 0.6,
}

return settings
