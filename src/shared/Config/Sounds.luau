--!strict
-- Arayüz ve silah sesleri (arayüz: Efe'nin paketi). Sadece istemcide çalınır (client/Util/Sfx); oyun mantığını etkilemez.
-- Arayüz sesleri Hidora Games grubuna yüklüdür (kişisel hesaptan yüklenen ses oyunda çalmaz); silah sesleri Creator Store'da herkese açık.
-- Id boşsa ("") o ses sessizce atlanır. Silah sesleri de burada (WeaponSounds; ağda ProjectileProtocol SOUND).
--   Volume          dosyaların kendi yüksekliği farklı, burada dengelenir (0..10); tiz sesler (2 kHz üstü
--                   ağırlıklı) kulağa daha yüksek gelir, bilerek ~8 dB kısık tutulur
--   MinInterval     sn; aynı ses bundan sık çalmaz (kalabalıkta üst üste binmesin)
--   Voices          aynı anda en fazla kaç kopya (varsayılan 1; dolunca en eskisi baştan başlar)
--   PitchVariance   her çalışta hız 1 ± bu kadar rastgele (tekrar eden sesler tekdüze olmasın)
--   Speed           çalma hızı (1 = dosyanın kendisi; düşükse daha yavaş ve pes)
--   StartAt/EndAt   sn; dosyanın sadece bu aralığı çalar, sonu kısılarak biter
--   FadeTime        sn; EndAt'ten önceki kısılma (varsayılan 0.6; kısa seslerde küçük, yoksa ses baştan kısık çalar)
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
		-- Efe: %20 kısıldı (1.6 -> 1.28); dosyanın başı atlanır (geç geliyordu; 0.3 yetmedi, 0.6)
		Revive = { Id = "rbxassetid://107760035034499", Volume = 1.28, StartAt = 0.6 }, -- revivesound
		Victory = { Id = "rbxassetid://134844353483368", Volume = 0.4 }, -- jingle_victory
		Defeat = { Id = "rbxassetid://137021076790407", Volume = 0.4 }, -- jingle_defeat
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
		-- Sandık açılış sahnelerinin sesi (Kişi 3; art/ses): açılışla aynı anda başlar, geçilince kesilir.
		ChestSceneCommon = { Id = "rbxassetid://105665311843784", Volume = 0.8 }, -- sandik_acilis_siradan
		ChestSceneRare = { Id = "rbxassetid://79399878078656", Volume = 0.6 }, -- sandik_acilis_nadir
		ChestSceneEpic = { Id = "rbxassetid://116641444577225", Volume = 0.5 }, -- sandik_acilis_destansi
		ChestSceneLegendary = { Id = "rbxassetid://125900962436255", Volume = 0.6 }, -- sandik_acilis_efsanevi
		SoulRoll = { Id = "rbxassetid://116427590346373", Volume = 1 }, -- Soul Çekme (Dönüş)
		SoulRare = { Id = "rbxassetid://138462801460432", Volume = 0.35 }, -- soulrare
		SoulMythic = { Id = "rbxassetid://112465655734814", Volume = 0.8 }, -- soulmythic
		EquipItem = { Id = "rbxassetid://87368139555015", Volume = 0.32 }, -- Ekipman Kuşanma
		EquipArmor = { Id = "rbxassetid://100930679753853", Volume = 1 }, -- armorkuşanma
		EquipmentUpgrade = { Id = "rbxassetid://129119728732469", Volume = 0.32 }, -- ekipmangeliştirme
		TreeUnlock = { Id = "rbxassetid://80105743257810", Volume = 1 }, -- Yetenek Ağacı Düğümü
		PurchaseSuccess = { Id = "rbxassetid://105095616706898", Volume = 0.8 }, -- satınalmabaşarılı
		DailyReward = { Id = "rbxassetid://82936857136907", Volume = 0.4 }, -- günlüködülalma

		-- Silahlar (Ekin'in listesi, Creator Store). Volume ölçülen yükseklikten: hepsi aynı seviyeye (-20 dB RMS
		-- x 0.6) çekildi; mermi başına çalan sık sesler ve yerde kalan ateş/iz bunun da x0.7'si.
		KunaiThrow = {
			Id = "rbxassetid://137951817204948",
			Volume = 0.75,
			MinInterval = 0.06,
			Voices = 3,
			PitchVariance = 0.06,
		},
		KunaiThrow2 = {
			Id = "rbxassetid://118093612783120",
			Volume = 0.53,
			MinInterval = 0.06,
			Voices = 3,
			PitchVariance = 0.06,
		},
		KunaiThrow3 = {
			Id = "rbxassetid://94303475810529",
			StartAt = 0.1, -- başı 0.13 sn sessiz
			Volume = 0.8,
			MinInterval = 0.06,
			Voices = 3,
			PitchVariance = 0.06,
		},
		ShurikenThrow = {
			Id = "rbxassetid://119868279005714",
			Volume = 0.68,
			MinInterval = 0.1,
			Voices = 2,
			PitchVariance = 0.05,
		},
		ShurikenThrow2 = {
			Id = "rbxassetid://138269694368715",
			Volume = 0.4,
			MinInterval = 0.1,
			Voices = 2,
			PitchVariance = 0.05,
		},
		KatanaSlash1 = { Id = "rbxassetid://140180249061198", Volume = 0.95, MinInterval = 0.1, Voices = 2 },
		KatanaSlash2 = { Id = "rbxassetid://77402320934458", Volume = 0.83, MinInterval = 0.1, Voices = 2 },
		MoonSlash1 = { Id = "rbxassetid://121493335012459", Volume = 0.52, MinInterval = 0.1, Voices = 2 },
		MoonSlash2 = { Id = "rbxassetid://74215939319319", Volume = 0.76, MinInterval = 0.1, Voices = 2 },
		SunAxeSwing = { Id = "rbxassetid://126128891354871", Volume = 0.21, MinInterval = 0.15, Voices = 2 },
		PrideAxeSwing = { Id = "rbxassetid://126340427970736", Volume = 0.23, MinInterval = 0.15, Voices = 2 },
		-- Sun Axe ve Pride Axe ortak savurma sesleri
		AxeSwing1 = { Id = "rbxassetid://137628815514180", Volume = 0.4, MinInterval = 0.15, Voices = 2 },
		AxeSwing2 = { Id = "rbxassetid://136324267541416", Volume = 0.36, MinInterval = 0.15, Voices = 2 },
		-- Yerde kalan ateş (Sun/Pride Axe, Lava Staff, Eruption): dosyalar 5-6 sn, ilk 1.6 sn'si çalar
		FireBurn = { Id = "rbxassetid://82555625627924", Volume = 0.51, MinInterval = 1, Voices = 2, EndAt = 1.6 },
		FireBurn2 = { Id = "rbxassetid://101541820780066", Volume = 0.2, MinInterval = 1, Voices = 2, EndAt = 1.6 },
		Thunder1 = {
			Id = "rbxassetid://113194639309225",
			Volume = 0.3,
			MinInterval = 0.08,
			Voices = 3,
			PitchVariance = 0.05,
		},
		Thunder2 = {
			Id = "rbxassetid://92090867642655",
			StartAt = 0.4, -- başı 0.45 sn sessiz
			Volume = 0.55,
			MinInterval = 0.08,
			Voices = 3,
			PitchVariance = 0.05,
		},
		StormCloud1 = { Id = "rbxassetid://116644751820648", Volume = 0.22, MinInterval = 0.12, Voices = 3 },
		StormCloud2 = { Id = "rbxassetid://138634141575642", Volume = 0.26, MinInterval = 0.12, Voices = 3 },
		AquaSplash = { Id = "rbxassetid://83673781452193", Volume = 0.41, MinInterval = 0.2, Voices = 2 },
		AquaSplash2 = {
			Id = "rbxassetid://9120607006",
			StartAt = 0.24, -- başı 0.26 sn sessiz
			Volume = 0.38,
			MinInterval = 0.2,
			Voices = 2,
		},
		Tsunami = { Id = "rbxassetid://126832940372429", Volume = 0.28, MinInterval = 0.3, Voices = 2 },
		Tsunami2 = {
			Id = "rbxassetid://81685821520353",
			StartAt = 1.3, -- dosya 5.9 sn; dalganın vurduğu kısım
			EndAt = 3.8,
			Volume = 0.45,
			MinInterval = 0.3,
			Voices = 2,
		},
		-- Ice Walker izi: parça 0.3 sn'de bir düşer, ses ~4 sn'de bir, dosyanın (4.9 sn) sessiz başı atlanıp 1.4 sn'si
		IceTrail = {
			Id = "rbxassetid://103076518786222",
			Volume = 1,
			MinInterval = 1, -- sıklığı WeaponSoundGaps belirler
			Voices = 2,
			StartAt = 0.55, -- başı 0.58 sn sessiz
			EndAt = 1.95,
		},
		IceTrail2 = {
			Id = "rbxassetid://113228447668477",
			EndAt = 1.4,
			Volume = 0.62,
			MinInterval = 1,
			Voices = 2,
		},
		IcicleThrow = { Id = "rbxassetid://123727968316364", Volume = 0.19, MinInterval = 0.2, Voices = 2 },
		IcicleThrow2 = {
			Id = "rbxassetid://138164656936890",
			StartAt = 0.13, -- başı 0.15 sn sessiz
			Volume = 0.45,
			MinInterval = 0.2,
			Voices = 2,
		},
		SandTornado = { Id = "rbxassetid://138466406484615", Volume = 0.58, MinInterval = 0.3, Voices = 2 },
		SandTornado2 = {
			Id = "rbxassetid://99582001511089",
			StartAt = 0.5, -- dosya 5 sn
			EndAt = 3.2,
			Volume = 0.75,
			MinInterval = 0.3,
			Voices = 2,
		},
		DesertStorm = {
			Id = "rbxassetid://2440672174",
			StartAt = 0.33, -- başı 0.36 sn sessiz
			Volume = 0.9,
			MinInterval = 0.3,
			Voices = 2,
		},
		DesertStorm2 = {
			Id = "rbxassetid://687874741",
			StartAt = 0.5, -- düz rüzgâr döngüsü; kaydı çok kısık
			EndAt = 3.5,
			Volume = 1.45,
			MinInterval = 0.3,
			Voices = 2,
		},
		BloodShot1 = {
			Id = "rbxassetid://180083298",
			Volume = 0.19,
			MinInterval = 0.06,
			Voices = 3,
			PitchVariance = 0.05,
		},
		BloodShot2 = {
			Id = "rbxassetid://7837535984",
			Volume = 0.2,
			MinInterval = 0.06,
			Voices = 3,
			PitchVariance = 0.05,
		},
		BloodStar1 = {
			Id = "rbxassetid://83125886062897",
			Volume = 0.22,
			MinInterval = 0.08,
			Voices = 3,
			PitchVariance = 0.05,
		},
		BloodStar2 = {
			Id = "rbxassetid://74832258407043",
			Volume = 0.26,
			MinInterval = 0.08,
			Voices = 3,
			PitchVariance = 0.05,
		},
		LavaBall1 = {
			Id = "rbxassetid://113831670560719",
			Volume = 0.26,
			MinInterval = 0.08,
			Voices = 3,
			PitchVariance = 0.05,
		},
		LavaBall2 = {
			Id = "rbxassetid://118217695193917",
			Volume = 0.33,
			MinInterval = 0.08,
			Voices = 3,
			PitchVariance = 0.05,
		},
		LavaLand1 = {
			Id = "rbxassetid://106071477740392",
			Volume = 0.14,
			MinInterval = 0.08,
			Voices = 3,
			PitchVariance = 0.05,
		},
		LavaLand2 = {
			Id = "rbxassetid://93339719982251",
			Volume = 0.12,
			MinInterval = 0.08,
			Voices = 3,
			PitchVariance = 0.05,
		},
		ArrowCharge = { Id = "rbxassetid://88501033211897", Volume = 0.29, MinInterval = 0.5, Bass = 6 }, -- Ekin: bas arttı
		ArrowRelease = { Id = "rbxassetid://138837782673055", Volume = 0.25, MinInterval = 0.1, Voices = 2, Bass = 6 },
		ArrowHit = { Id = "rbxassetid://127230566810747", Volume = 0.28, MinInterval = 0.1, Voices = 2, Bass = 6 },

		-- Yeni silahlar (Ekin seçti). Volume eski silah sesleriyle aynı seviyeye çekildi; zincir (ChainSpin) bunun x0.7'si.
		PistolShot1 = {
			Id = "rbxassetid://115910931041263",
			StartAt = 0.01,
			EndAt = 0.68,
			FadeTime = 0.08,
			Volume = 0.33,
			MinInterval = 0.1,
			Voices = 2,
			PitchVariance = 0.05,
		},
		PistolShot2 = {
			Id = "rbxassetid://1583819337",
			StartAt = 0.1,
			EndAt = 0.67,
			FadeTime = 0.08,
			Volume = 0.14,
			MinInterval = 0.1,
			Voices = 2,
			PitchVariance = 0.05,
		},
		StingerShot = {
			Id = "rbxassetid://9120704522",
			StartAt = 0.05,
			EndAt = 0.3,
			FadeTime = 0.08,
			Volume = 1.52,
			MinInterval = 0.1,
			Voices = 2,
			PitchVariance = 0.05,
		},
		RocketFire = {
			Id = "rbxassetid://139048208305901",
			StartAt = 0.03,
			EndAt = 1.2,
			FadeTime = 0.08,
			Volume = 0.13,
			MinInterval = 0.1,
			Voices = 2,
			PitchVariance = 0.05,
		},
		RocketBlast1 = {
			Id = "rbxassetid://111127129392411",
			EndAt = 0.82,
			FadeTime = 0.08,
			Volume = 0.38,
			MinInterval = 0.1,
			Voices = 2,
			PitchVariance = 0.05,
		},
		RocketBlast2 = {
			Id = "rbxassetid://134825578212679",
			EndAt = 1.1,
			FadeTime = 0.08,
			Volume = 0.14,
			MinInterval = 0.1,
			Voices = 2,
			PitchVariance = 0.05,
		},
		ChainSpin1 = {
			Id = "rbxassetid://9113763590",
			StartAt = 0.03,
			EndAt = 0.73,
			FadeTime = 0.08,
			Volume = 0.46,
			MinInterval = 0.3,
			Voices = 1,
			PitchVariance = 0.05,
		},
		ChainSpin2 = {
			Id = "rbxassetid://81263239672702",
			EndAt = 0.4,
			FadeTime = 0.08,
			Volume = 0.54,
			MinInterval = 0.3,
			Voices = 1,
			PitchVariance = 0.05,
		},
		ChainSpin3 = {
			Id = "rbxassetid://9113763639",
			StartAt = 0.08,
			EndAt = 1.17,
			FadeTime = 0.08,
			Volume = 0.18,
			MinInterval = 0.3,
			Voices = 1,
			PitchVariance = 0.05,
		},
		RuptureSlash1 = {
			Id = "rbxassetid://70638877241542",
			EndAt = 1.38,
			FadeTime = 0.08,
			Volume = 0.19,
			MinInterval = 0.1,
			Voices = 2,
			PitchVariance = 0.05,
		},
		RuptureSlash2 = {
			Id = "rbxassetid://81594066943119",
			StartAt = 0.13,
			EndAt = 0.73,
			FadeTime = 0.08,
			Volume = 0.24,
			MinInterval = 0.1,
			Voices = 2,
			PitchVariance = 0.05,
		},
		QuickStab1 = {
			Id = "rbxassetid://102007042444066",
			EndAt = 0.53,
			FadeTime = 0.08,
			Volume = 0.27,
			MinInterval = 0.1,
			Voices = 2,
			PitchVariance = 0.05,
		},
		QuickStab2 = {
			Id = "rbxassetid://105153600145468",
			StartAt = 0.03,
			EndAt = 0.88,
			FadeTime = 0.08,
			Volume = 0.24,
			MinInterval = 0.1,
			Voices = 2,
			PitchVariance = 0.05,
		},
		LaserBeam1 = {
			Id = "rbxassetid://6603571443",
			EndAt = 0.57,
			FadeTime = 0.08,
			Volume = 0.72,
			MinInterval = 0.1,
			Voices = 2,
			PitchVariance = 0.05,
		},
		LaserBeam2 = {
			Id = "rbxassetid://6440571654",
			EndAt = 0.75,
			FadeTime = 0.08,
			Volume = 0.64,
			MinInterval = 0.1,
			Voices = 2,
			PitchVariance = 0.05,
		},
		ShearSnip1 = {
			Id = "rbxassetid://9113450910",
			StartAt = 0.11,
			EndAt = 0.53,
			FadeTime = 0.08,
			Speed = 0.85,
			Volume = 1.17,
			MinInterval = 0.1,
			Voices = 2,
			PitchVariance = 0.05,
		},
		ShearSnip2 = {
			Id = "rbxassetid://130600681798347",
			EndAt = 0.47,
			FadeTime = 0.08,
			Volume = 0.24,
			MinInterval = 0.1,
			Voices = 2,
			PitchVariance = 0.05,
		},
		SpearThrow1 = {
			Id = "rbxassetid://9120704346",
			StartAt = 0.15,
			EndAt = 1.2,
			FadeTime = 0.08,
			Volume = 0.41,
			MinInterval = 0.1,
			Voices = 2,
			PitchVariance = 0.05,
		},
		SpearThrow2 = {
			Id = "rbxassetid://80454497832356",
			StartAt = 0.05,
			EndAt = 1.15,
			FadeTime = 0.08,
			Speed = 0.85,
			Volume = 0.47,
			MinInterval = 0.1,
			Voices = 2,
			PitchVariance = 0.05,
		},
		SpearThrow3 = {
			Id = "rbxassetid://9126232049",
			StartAt = 0.2,
			EndAt = 1.2,
			FadeTime = 0.08,
			Volume = 0.53,
			MinInterval = 0.1,
			Voices = 2,
			PitchVariance = 0.05,
		},
		SpearCut = {
			Id = "rbxassetid://121823203989463",
			StartAt = 0.11,
			EndAt = 0.59,
			FadeTime = 0.08,
			Volume = 0.23,
			MinInterval = 0.1,
			Voices = 2,
			PitchVariance = 0.05,
		},

		-- Soul yetenekleri (AbilitySounds; Ekin seçti)
		BlastGodLand = { Id = "rbxassetid://138533090376585", Volume = 0.67, EndAt = 1.9 },
		DevilChildHands = { Id = "rbxassetid://9113546474", Volume = 1.72 },
		HalfFrost = { Id = "rbxassetid://9125611419", Volume = 0.33, StartAt = 0.5 },
		InsectStab = { Id = "rbxassetid://129958694882528", Volume = 0.55, StartAt = 0.03 },
		ThunderclapCharge = { Id = "rbxassetid://9126001142", Volume = 1.38, StartAt = 0.35, EndAt = 1.35 },
		ThunderclapDash = { Id = "rbxassetid://133005872302726", Volume = 0.29, EndAt = 1.5, Voices = 3 },
		CrowFlame = { Id = "rbxassetid://123105916302371", Volume = 0.35, StartAt = 0.15, EndAt = 2.5 },
		CrowNight = { Id = "rbxassetid://1837834257", Volume = 0.59, StartAt = 0.29 },
		CrowCall = { Id = "rbxassetid://5829815715", Volume = 1.15, StartAt = 0.2, EndAt = 2.5 },
		FlameDash = { Id = "rbxassetid://99103887547716", Volume = 0.3, EndAt = 1.8 },
		FlameCharge = { Id = "rbxassetid://111280053910468", Volume = 3.46 },
		GodspeedChain = { Id = "rbxassetid://92090867642655", Volume = 0.72, StartAt = 0.41, EndAt = 1.5 },
		GodspeedAura = { Id = "rbxassetid://73292483968506", Volume = 1.38 },
		LoveWhip = { Id = "rbxassetid://9125959352", Volume = 0.9, StartAt = 0.18, EndAt = 2.1 },
		LoveMark = { Id = "rbxassetid://9125635009", Volume = 1.41, StartAt = 0.05, EndAt = 3.5 },
		PrinceKick = { Id = "rbxassetid://110811984790106", Volume = 0.41, StartAt = 0.27, EndAt = 2.4 },
		PrinceBlaze = { Id = "rbxassetid://124592231115007", Volume = 0.39, EndAt = 2.2 },
		HunterDash = { Id = "rbxassetid://130170349352056", Volume = 0.46, StartAt = 0.18 },
		BerserkStart = { Id = "rbxassetid://108556882605862", Volume = 0.39, StartAt = 0.03 },
		SpiralFlight = { Id = "rbxassetid://120609495337773", Volume = 0.49, EndAt = 1.6 },
		SpiralBlast = { Id = "rbxassetid://137231920197356", Volume = 0.38 },
		SlayerBeam = { Id = "rbxassetid://113363294416214", Volume = 0.46, EndAt = 1.8 },
		SlayerBeam2 = { Id = "rbxassetid://100314935265480", Volume = 0.196, EndAt = 1.3, FadeTime = 0.08 },
		-- Meteorun yere çarpması: BossBlast dosyasının yavaşlatılmış, daha tok hali; SlayerFire ile aynı anda çalar
		SlayerImpact = { Id = "rbxassetid://9125484743", Volume = 0.25, Speed = 0.8, EndAt = 1.5, FadeTime = 0.08 },
		SlayerFire = { Id = "rbxassetid://111280053910468", Volume = 3.49, EndAt = 4.4 },
		PanHimeShield = { Id = "rbxassetid://135542215299934", Volume = 0.33 },
		MonarchExtract = { Id = "rbxassetid://127701594884286", Volume = 0.51, StartAt = 0.3, EndAt = 1.5 },
		MonarchArise = { Id = "rbxassetid://92002374732684", Volume = 0.98 },
		ArchwizardBlast = { Id = "rbxassetid://125417367477972", Volume = 0.45, EndAt = 2.5 },
		StrongestSlash = { Id = "rbxassetid://128510681311942", Volume = 0.37, StartAt = 0.3, EndAt = 1.34 },
		HunterCyclone = { Id = "rbxassetid://73397995718649", Volume = 0.56, StartAt = 0.3 },
		GreatswordCleave = { Id = "rbxassetid://107073250463751", Volume = 0.27, StartAt = 0.24, EndAt = 2.23 },
		DattebayoSurge = { Id = "rbxassetid://93424230108648", Volume = 0.43, StartAt = 0.46, EndAt = 2.64 },
		ShinobiLightning = { Id = "rbxassetid://9116274415", Volume = 0.74, StartAt = 0.49 },
		HonoredBlue = { Id = "rbxassetid://9126102694", Volume = 0.36, StartAt = 0.11, EndAt = 2.61 },
		HonoredRed = { Id = "rbxassetid://130269987041053", Volume = 0.83, StartAt = 1.73, EndAt = 3.94 },
		HonoredVoid = { Id = "rbxassetid://9120059060", Volume = 0.52, EndAt = 2.64 },
		ShinobiArrow = { Id = "rbxassetid://71940599521278", Volume = 0.41, EndAt = 1.93 },
		PanHimeRevive = { Id = "rbxassetid://9116395085", Volume = 7.15, StartAt = 0.49, EndAt = 4 },
		SlayerCharge = { Id = "rbxassetid://113662490644023", EndAt = 1.5, FadeTime = 0.08, Volume = 0.13 },
		BlastGodJump = {
			Id = "rbxassetid://91480328878047",
			StartAt = 0.04,
			EndAt = 1.0,
			FadeTime = 0.08,
			Volume = 0.24,
		},
		ShinobiBurst = { Id = "rbxassetid://93664018931780", EndAt = 0.78, FadeTime = 0.08, Volume = 0.38 },
		HalfFire1 = { Id = "rbxassetid://103911273184692", StartAt = 0.21, EndAt = 1.4, FadeTime = 0.08, Volume = 0.21 },
		HalfFire2 = { Id = "rbxassetid://99265113726181", StartAt = 0.24, EndAt = 1.44, FadeTime = 0.08, Volume = 0.24 },
		-- Pasifler (kısık: Q'dan ~7-11 dB aşağıda; sıklığı PassiveSoundGap belirler)
		HeroStand = { Id = "rbxassetid://114700932959965", Volume = 0.13, StartAt = 0.09, EndAt = 0.61 },
		KnightGuard = { Id = "rbxassetid://9119072674", Volume = 0.17, EndAt = 0.35 },
		PrinceMeal = { Id = "rbxassetid://70429057022490", Volume = 1.9, EndAt = 1.07 },
		WaterBless = { Id = "rbxassetid://72842661683082", Volume = 0.71, StartAt = 0.32 },
		GodspeedDodge = { Id = "rbxassetid://9116275998", Volume = 0.17, StartAt = 0.07, EndAt = 1.16 },
		HonoredBarrier = { Id = "rbxassetid://9114343910", Volume = 1.53, StartAt = 0.51, EndAt = 1.09 },
		BloodHammer = { Id = "rbxassetid://94238955194144", Volume = 0.24, StartAt = 0.13, EndAt = 0.84 },
		PsychicSalt = { Id = "rbxassetid://72507637804242", Volume = 0.07, EndAt = 1.52 },
		BanditCombo = { Id = "rbxassetid://133943067080826", Volume = 0.08, EndAt = 0.43 },
		DomainCut = { Id = "rbxassetid://140203539654892", Volume = 0.36, EndAt = 0.5 },
		DevilHold = { Id = "rbxassetid://9105467029", Volume = 0.23, StartAt = 0.17, EndAt = 0.56 },
		ShinobiSpark = { Id = "rbxassetid://9116278351", Volume = 0.13 },
		MonarchRise = { Id = "rbxassetid://9125989548", Volume = 0.22, StartAt = 0.43, EndAt = 1.76 },
		SweatPop = { Id = "rbxassetid://129848017786439", Volume = 0.12, EndAt = 0.58 },
		DattebayoHeal = { Id = "rbxassetid://132624504008840", EndAt = 0.97, FadeTime = 0.08, Volume = 0.11 },
		DemonGirlBurn = { Id = "rbxassetid://111751465660035", EndAt = 0.78, FadeTime = 0.08, Volume = 0.09 },

		ArchwizardChant1 = {
			Id = "rbxassetid://101937236820642",
			StartAt = 1.76,
			EndAt = 3.76,
			FadeTime = 0.08,
			Volume = 0.127,
		},
		ArchwizardChant2 = {
			Id = "rbxassetid://114080552800319",
			StartAt = 0.12,
			EndAt = 2.12,
			FadeTime = 0.08,
			Volume = 0.236,
		},

		-- Petal Blades ve Blossom Ring: kesik ve rüzgar aynı anda (Ekin seçti)
		PetalCut1 = {
			Id = "rbxassetid://9119749145",
			StartAt = 0.02,
			EndAt = 0.26,
			FadeTime = 0.08,
			Volume = 0.234,
			Voices = 2,
			PitchVariance = 0.05,
		},
		PetalCut2 = {
			Id = "rbxassetid://130842421411875",
			EndAt = 0.18,
			FadeTime = 0.08,
			Volume = 1.989,
			Voices = 2,
			PitchVariance = 0.05,
		},
		PetalWind1 = {
			Id = "rbxassetid://9113079455",
			StartAt = 0.28,
			EndAt = 1.06,
			FadeTime = 0.08,
			Volume = 0.203,
			Voices = 2,
			PitchVariance = 0.05,
		},
		PetalWind2 = {
			Id = "rbxassetid://9113079624",
			StartAt = 0.39,
			EndAt = 1.17,
			FadeTime = 0.08,
			Volume = 0.218,
			Voices = 2,
			PitchVariance = 0.05,
		},

		-- Boss saldırıları (BossSounds, BossLayers; Ekin seçti)
		DemonRoar = {
			Id = "rbxassetid://102409839001527",
			StartAt = 0.07,
			EndAt = 2.55,
			FadeTime = 0.08,
			Volume = 0.201,
		},
		BloodSpikes1 = {
			Id = "rbxassetid://112172878334797",
			EndAt = 0.98,
			FadeTime = 0.08,
			Volume = 0.6,
			Voices = 2,
			PitchVariance = 0.05,
		},
		BloodSpikes2 = {
			Id = "rbxassetid://89882424353628",
			StartAt = 0.04,
			EndAt = 1,
			FadeTime = 0.08,
			Volume = 0.241,
			Voices = 2,
			PitchVariance = 0.05,
		},
		BossWhipBlood1 = {
			Id = "rbxassetid://8164951181",
			StartAt = 0.11,
			EndAt = 0.59,
			FadeTime = 0.08,
			Volume = 0.208,
			Voices = 2,
			PitchVariance = 0.05,
		},
		BossWhipBlood2 = {
			Id = "rbxassetid://73721371926276",
			StartAt = 0.07,
			EndAt = 0.55,
			FadeTime = 0.08,
			Volume = 0.225,
			Voices = 2,
			PitchVariance = 0.05,
		},
		BossWhipBlood3 = {
			Id = "rbxassetid://9120627691",
			EndAt = 0.41,
			FadeTime = 0.08,
			Volume = 0.362,
			Voices = 2,
			PitchVariance = 0.05,
		},
		BloodWave = {
			Id = "rbxassetid://94286084940962",
			StartAt = 0.01,
			EndAt = 1.15,
			FadeTime = 0.08,
			Volume = 0.49,
			Voices = 2,
			PitchVariance = 0.05,
		},
		BossWhip1 = {
			Id = "rbxassetid://9113612888",
			StartAt = 0.02,
			EndAt = 0.28,
			FadeTime = 0.08,
			Speed = 0.85,
			Volume = 1.77,
			Voices = 2,
			PitchVariance = 0.05,
		},
		BossWhip2 = {
			Id = "rbxassetid://9113611449",
			StartAt = 0.04,
			EndAt = 0.39,
			FadeTime = 0.08,
			Speed = 0.85,
			Volume = 1.23,
			Voices = 2,
			PitchVariance = 0.05,
		},
		BossWhip3 = {
			Id = "rbxassetid://9113612424",
			StartAt = 0.02,
			EndAt = 0.28,
			FadeTime = 0.08,
			Volume = 2.35,
			Voices = 2,
			PitchVariance = 0.05,
		},
		BossBlast = {
			Id = "rbxassetid://9125484743",
			EndAt = 1.5,
			FadeTime = 0.08,
			Volume = 0.28,
			Voices = 2,
			PitchVariance = 0.05,
		},
		BossDash1 = {
			Id = "rbxassetid://127269027780741",
			StartAt = 0.07,
			EndAt = 0.78,
			FadeTime = 0.08,
			Volume = 0.25,
			Voices = 2,
			PitchVariance = 0.05,
		},
		BossDash2 = {
			Id = "rbxassetid://128243710043038",
			StartAt = 0.09,
			EndAt = 0.56,
			FadeTime = 0.08,
			Volume = 0.38,
			Voices = 2,
			PitchVariance = 0.05,
		},
		MoonBlade1 = {
			Id = "rbxassetid://78598828697350",
			StartAt = 0.13,
			EndAt = 0.72,
			FadeTime = 0.08,
			Volume = 0.18,
			Voices = 2,
			PitchVariance = 0.05,
		},
		MoonBlade2 = {
			Id = "rbxassetid://70722645550296",
			StartAt = 0.13,
			EndAt = 0.78,
			FadeTime = 0.08,
			Volume = 0.49,
			Voices = 2,
			PitchVariance = 0.05,
		},
		MoonBladeHeavy = {
			Id = "rbxassetid://121272356429838",
			StartAt = 0.04,
			EndAt = 0.35,
			FadeTime = 0.08,
			Speed = 0.85,
			Volume = 0.51,
			Voices = 2,
			PitchVariance = 0.05,
		},
		BossPunch1 = {
			Id = "rbxassetid://82235785832022",
			EndAt = 0.5,
			FadeTime = 0.08,
			Volume = 0.1,
			Voices = 2,
			PitchVariance = 0.05,
		},
		BossPunch2 = {
			Id = "rbxassetid://113828106042161",
			StartAt = 0.02,
			EndAt = 0.35,
			FadeTime = 0.08,
			Volume = 0.15,
			Voices = 2,
			PitchVariance = 0.05,
		},
		BossSlam1 = {
			Id = "rbxassetid://107670829150182",
			EndAt = 0.54,
			FadeTime = 0.08,
			Volume = 0.17,
			Voices = 2,
			PitchVariance = 0.05,
		},
		BossSlam2 = {
			Id = "rbxassetid://128730858767696",
			StartAt = 0.19,
			EndAt = 1.45,
			FadeTime = 0.08,
			Volume = 0.16,
			Voices = 2,
			PitchVariance = 0.05,
		},
	},

	-- Açılan sandıkların en yükseğinin nadirliği -> ses (listede olmayan: ChestOpen).
	ChestSounds = {
		Rare = "ChestOpenRare",
		Epic = "ChestOpenRare",
		Legendary = "ChestOpenRare",
		Mythic = "ChestOpenMythic",
	},
	-- Kendi açılış sahnesi olan sandıklar: açılışın başından sonuna çalan ses (Id boşsa ChestSounds çalar).
	ChestOpenings = {
		Common = "ChestSceneCommon",
		Rare = "ChestSceneRare",
		Epic = "ChestSceneEpic",
		Legendary = "ChestSceneLegendary",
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

	-- Silah sesleri: silah ID'si -> an -> sırayla çalan sesler (birden çoksa her çalışta sıradaki).
	-- Sunucu anı bildirir; takım arkadaşının silahı TeammateVolume kadar (0: hiç duyulmaz).
	--   Fire     atış (mermi başına ya da atış başına, silaha göre)
	--   Burn     yerde kalan ateş başlar      Land  lav topu yere düşer      Icicle  Ice Age sarkıtları
	--   Charge   atıştan ChargeLead sn önce   Hit   okun isabeti (Echo Arrow'da yankı vuruşunda, Spear of Heaven'da mızrak ucu)
	--   Star     Supernova kan yıldızı patlar             Slash  Divine Rupture yan kesikleri      Beam  Elish lazeri
	--   Wind     Petal Blades ve Blossom Ring rüzgarı (Fire kesiğiyle aynı anda)
	WeaponVolume = 0.375, -- tüm silah seslerinin çarpanı (Ekin: önce %50, sonra %25 daha kısıldı); sesler arası denge Volume'larda
	TeammateVolume = 0, -- Ekin: oyuncu takım arkadaşlarının silah seslerini duymaz (0 = hiç çalmaz)
	-- Aynı anda en fazla bu kadar silah sesi (istemci). Doluysa takım arkadaşının yeni sesi çalmaz; kendi
	-- silahının sesi takım arkadaşının en eski sesini keserek çalar.
	MaxWeaponSounds = 8,
	WeaponTreble = -6, -- dB; Ekin: silah seslerindeki tizler kısıldı (tüm silah sesleri ortak ekolayzırdan geçer)
	-- Ekin: silah sesleri çok sık. Aynı silahın aynı anı (WeaponSounds) bundan sık çalmaz (sn; sunucuda).
	WeaponSoundGap = 2,
	-- Buz izi daha seyrek: iki ses dönüşümlü çalsa da ~4 sn'de bir (Ekin: çok sık tekrar ediyordu).
	WeaponSoundGaps = {
		weapon_ice_walker = { Fire = 4 },
		weapon_ice_age = { Fire = 4 },
		-- Zincir sürekli döner; sadece düşmana değince ve seyrek duyulur.
		weapon_spear_of_heaven = { Fire = 4 },
		weapon_last_chance = { Fire = 4 },
		-- Yapraklar sürekli keser; kesik ve rüzgar birlikte, seyrek duyulur.
		weapon_petal_blades = { Fire = 3, Wind = 3 },
		weapon_blossom_ring = { Fire = 3, Wind = 3 },
	},
	WeaponSounds = {
		weapon_petal_blades = { Fire = { "PetalCut1", "PetalCut2" }, Wind = { "PetalWind1", "PetalWind2" } },
		weapon_blossom_ring = { Fire = { "PetalCut1", "PetalCut2" }, Wind = { "PetalWind1", "PetalWind2" } },
		weapon_kunai = { Fire = { "KunaiThrow", "KunaiThrow2", "KunaiThrow3" } },
		weapon_kunai_storm = { Fire = { "KunaiThrow", "KunaiThrow2", "KunaiThrow3" } },
		weapon_shuriken = { Fire = { "ShurikenThrow", "ShurikenThrow2" } },
		weapon_shuriken_barrage = { Fire = { "ShurikenThrow", "ShurikenThrow2" } },
		weapon_katana = { Fire = { "KatanaSlash1", "KatanaSlash2" } },
		weapon_moon_slash = { Fire = { "MoonSlash1", "MoonSlash2" } },
		weapon_sun_axe = { Fire = { "SunAxeSwing", "AxeSwing1", "AxeSwing2" }, Burn = { "FireBurn", "FireBurn2" } },
		weapon_pride_axe = { Fire = { "PrideAxeSwing", "AxeSwing1", "AxeSwing2" }, Burn = { "FireBurn", "FireBurn2" } },
		weapon_thunderbolt = { Fire = { "Thunder1", "Thunder2" } },
		weapon_storm_cloud = { Fire = { "StormCloud1", "StormCloud2" } },
		weapon_aqua_splash = { Fire = { "AquaSplash", "AquaSplash2" } },
		weapon_tsunami = { Fire = { "Tsunami", "Tsunami2" } },
		weapon_ice_walker = { Fire = { "IceTrail", "IceTrail2" } },
		weapon_ice_age = { Fire = { "IceTrail", "IceTrail2" }, Icicle = { "IcicleThrow", "IcicleThrow2" } },
		weapon_sand_tornado = { Fire = { "SandTornado", "SandTornado2" } },
		weapon_desert_storm = { Fire = { "DesertStorm", "DesertStorm2" } },
		weapon_bloodshot = { Fire = { "BloodShot1", "BloodShot2" } },
		weapon_supernova = { Fire = { "BloodShot1", "BloodShot2" }, Star = { "BloodStar1", "BloodStar2" } },
		weapon_lava_staff = {
			Fire = { "LavaBall1", "LavaBall2" },
			Land = { "LavaLand1", "LavaLand2" },
			Burn = { "FireBurn", "FireBurn2" },
		},
		weapon_eruption = {
			Fire = { "LavaBall1", "LavaBall2" },
			Land = { "LavaLand1", "LavaLand2" },
			Burn = { "FireBurn", "FireBurn2" },
		},
		weapon_quincy_arrow = { Charge = { "ArrowCharge" }, Fire = { "ArrowRelease" }, Hit = { "ArrowHit" } },
		weapon_echo_arrow = { Charge = { "ArrowCharge" }, Fire = { "ArrowRelease" }, Hit = { "ArrowHit" } },
		weapon_grand_shears = { Fire = { "ShearSnip1", "ShearSnip2" } },
		weapon_blood_shears = { Fire = { "ShearSnip1", "ShearSnip2" } },
		weapon_cain_abel = { Fire = { "PistolShot1", "PistolShot2" } },
		weapon_sin_virtue = { Fire = { "PistolShot1", "PistolShot2" } },
		weapon_hornet = { Fire = { "StingerShot" } },
		weapon_raiko = { Fire = { "RocketFire" }, Land = { "RocketBlast1", "RocketBlast2" } },
		weapon_longinus = { Fire = { "SpearThrow1", "SpearThrow2", "SpearThrow3" } },
		weapon_divine_rupture = {
			Fire = { "SpearThrow1", "SpearThrow2", "SpearThrow3" },
			Slash = { "RuptureSlash1", "RuptureSlash2" },
		},
		weapon_enuma = { Fire = { "QuickStab1", "QuickStab2" } },
		weapon_elish = { Fire = { "QuickStab1", "QuickStab2" }, Beam = { "LaserBeam1", "LaserBeam2" } },
		weapon_spear_of_heaven = {
			Fire = { "ChainSpin1", "ChainSpin2", "ChainSpin3" },
			Hit = { "SpearCut" },
		},
		weapon_last_chance = { Fire = { "ChainSpin1", "ChainSpin2", "ChainSpin3" }, Hit = { "SpearCut" } },
	},
	-- Charge sesi atıştan bu kadar sn önce başlar (ArrowCharge dosyası 1.6 sn).
	ChargeLead = 1.5,

	-- Boss saldırı sesleri: boss ID'si -> saldırı ID'si -> sırayla çalan sesler. Vuruş anında (atılmada kalkışta)
	-- çalar, takımdaki herkes duyar. Listede olmayan saldırı sessizdir.
	BossVolume = 0.375, -- tüm boss seslerinin çarpanı; WeaponVolume ile aynı ölçek
	BossSoundGap = 0.3, -- sn; çok vuruşlu saldırı (yumruk barajı, dokunaçlar) bundan sık ses çıkarmaz
	BossSounds = {
		boss_upper_moon_warrior = {
			shockwave = { "BossSlam1", "BossSlam2" },
			combo = { "BossPunch1", "BossPunch2" },
			dash = { "BossDash1", "BossDash2" },
			fist_barrage = { "BossPunch1", "BossPunch2" },
			leap_slam = { "BossSlam1", "BossSlam2" },
		},
		boss_crescent_moon_demon = {
			crescent_slash = { "MoonBlade1", "MoonBlade2" },
			moon_dance = { "MoonBlade1", "MoonBlade2" },
			piercing_moon = { "BossDash1", "BossDash2" },
			moonfall = { "MoonBladeHeavy" },
			crescent_barrage = { "MoonBlade1", "MoonBlade2" },
			moon_wheel = { "MoonBlade1", "MoonBlade2" },
			lunar_execution = { "MoonBladeHeavy" },
			moon_pursuit = { "BossDash1", "BossDash2" },
			great_slash = { "MoonBladeHeavy" },
			slash_barrage = { "MoonBlade1", "MoonBlade2" },
			half_moon_sweep = { "MoonBladeHeavy" },
		},
		boss_demon_lord = {
			entry_roar = { "DemonRoar" },
			blood_wave = { "BloodWave" },
			blood_spikes = { "BloodSpikes1", "BloodSpikes2" },
			blood_spikes_p2 = { "BloodSpikes1", "BloodSpikes2" },
			spike_pounce = { "BossDash1", "BossDash2" },
			whip_lash = { "BossWhip1", "BossWhip2", "BossWhip3" },
			whip_spear = { "BossWhip1", "BossWhip2", "BossWhip3" },
			summon = { "BossBlast" },
			counter = { "BossBlast" },
			tentacles = { "BossWhip1", "BossWhip2", "BossWhip3" },
			blood_dash = { "BossDash1", "BossDash2" },
		},
	},
	-- Aynı düzen; saldırının BossSounds sesiyle aynı anda, üstüne çalar (ör. kırbaçta kan sıçraması).
	BossLayers = {
		boss_demon_lord = {
			whip_lash = { "BossWhipBlood1", "BossWhipBlood2", "BossWhipBlood3" },
			whip_spear = { "BossWhipBlood1", "BossWhipBlood2", "BossWhipBlood3" },
			tentacles = { "BossWhipBlood1", "BossWhipBlood2", "BossWhipBlood3" },
		},
	},

	-- Soul yetenek sesleri: Soul ID'si -> an -> sırayla çalan sesler. Sadece yeteneği kullanan duyar.
	--   Skill, Ultimate  yetenek kullanılınca       Recast  Q'nun ikinci basışı
	--   Land   Blast God yere iner                  Dash    Thunderclap'in her atılması
	--   Blast  sonradan gelen patlama (Dattebayo shurikeni, Crimson Archwizard, The Honored One Kırmızı, The Slayer meteoru,
	--          Vengeful Shinobi Q'sunun sonu, Half-Cold Half-Hot'ta buz çözülürken)
	--   Impact  The Slayer meteoru yere çarpar (Blast'teki ateş sesinin üstüne biner)
	--   Crows  Crow Ninja ultisinin üstüne binen karga sesi
	--   Passive  pasifin belli bir anı (engelleme, iyileştirme, pençe; anı Soul modülü bildirir)
	AbilityVolume = 0.375, -- tüm Soul seslerinin çarpanı; WeaponVolume ile aynı ölçek, Volume'lar kıyaslanabilir
	-- Pasif sesleri (AbilitySounds'taki Passive anı) kafa şişirmesin: pasif daha sık çalışsa da ses atlanır, etki sürer.
	-- Nadir ve hayati olanlar (ölümden dönme, düşük canda iyileşme) hep duyulur.
	PassiveSoundGap = 15,
	PassiveSharedGap = 5,
	PassiveAlwaysHeard = { soul_c_class_hero = true, soul_dattebayo = true },
	AbilitySounds = {
		soul_blast_god = { Skill = { "BlastGodJump" }, Land = { "BlastGodLand" }, Passive = { "SweatPop" } },
		soul_devil_child = { Skill = { "DevilChildHands" }, Passive = { "DevilHold" } },
		soul_half_cold_half_hot = { Skill = { "HalfFrost" }, Blast = { "HalfFire1", "HalfFire2" } },
		soul_insect_pillar = { Skill = { "InsectStab" } },
		soul_thunderclap = { Skill = { "ThunderclapCharge" }, Dash = { "ThunderclapDash" } },
		soul_crow_ninja = { Skill = { "CrowFlame" }, Ultimate = { "CrowNight" }, Crows = { "CrowCall" } },
		soul_flame_pillar = { Skill = { "FlameDash" }, Ultimate = { "FlameCharge" } },
		soul_godspeed_assassin = {
			Skill = { "GodspeedChain" },
			Ultimate = { "GodspeedAura" },
			Passive = { "GodspeedDodge" },
		},
		soul_love_pillar = { Skill = { "LoveWhip" }, Ultimate = { "LoveMark" } },
		soul_mr_prince = { Skill = { "PrinceKick" }, Ultimate = { "PrinceBlaze" }, Passive = { "PrinceMeal" } },
		soul_pirate_hunter = { Skill = { "HunterDash" }, Ultimate = { "HunterCyclone" } },
		soul_black_swordsman = { Skill = { "GreatswordCleave" }, Ultimate = { "BerserkStart" } },
		soul_dattebayo = {
			Skill = { "DattebayoSurge" },
			Ultimate = { "SpiralFlight" },
			Blast = { "SpiralBlast" },
			Passive = { "DattebayoHeal" },
		},
		soul_the_slayer = {
			Skill = { "SlayerBeam", "SlayerBeam2" },
			Ultimate = { "SlayerCharge" },
			Impact = { "SlayerImpact" },
			Blast = { "SlayerFire" },
		},
		soul_pan_hime = { Skill = { "PanHimeShield" }, Ultimate = { "PanHimeRevive" } },
		soul_shadow_monarch = {
			Skill = { "MonarchExtract" },
			Ultimate = { "MonarchArise" },
			Passive = { "MonarchRise" },
		},
		soul_crimson_archwizard = { Skill = { "ArchwizardChant1", "ArchwizardChant2" }, Blast = { "ArchwizardBlast" } },
		soul_humanitys_strongest = { Skill = { "StrongestSlash" } },
		soul_vengeful_shinobi = {
			Skill = { "ShinobiLightning" },
			Ultimate = { "ShinobiArrow" },
			Blast = { "ShinobiBurst" },
			Passive = { "ShinobiSpark" },
		},
		soul_honored_one = {
			Skill = { "HonoredBlue" },
			Blast = { "HonoredRed" },
			Ultimate = { "HonoredVoid" },
			Passive = { "HonoredBarrier" },
		},
		soul_c_class_hero = { Passive = { "HeroStand" } },
		soul_bronze_magic_knight = { Passive = { "KnightGuard" } },
		soul_goddess_of_water = { Passive = { "WaterBless" } },
		soul_blood_fiend = { Passive = { "BloodHammer" } },
		soul_greatest_psychic = { Passive = { "PsychicSalt" } },
		soul_demon_girl = { Passive = { "DemonGirlBurn" } },
		soul_desert_bandit = { Passive = { "BanditCombo" } },
		soul_simple_domain_user = { Passive = { "DomainCut" } },
	},
}

return settings
