--!strict
-- Hile koruması (iş planı F2-11): remote hız sınırları ve oyuncu hız kontrolü.
-- Sınırlar normal oyunun rahatça altında kalmayacak kadar geniş tutulur; amaç spam ve ışınlanmayı
-- durdurmak, oyuncuyu cezalandırmak değil.
local Types = require(script.Parent.Parent.Types)

local settings: Types.SecuritySettings = {
	Remotes = {
		CardPick = { Rate = 2, Burst = 4 }, -- kart seçimi: seviye başına 1
		CardAction = { Rate = 3, Burst = 6 }, -- kart yenileme / atlama / sürgün (haklar pasif ağaçtan, sayılı)
		PartyRequest = { Rate = 3, Burst = 8 }, -- parti düğmeleri (PartyService ayrıca sınırlar)
		ReviveRequest = { Rate = 1, Burst = 2 }, -- diriltme: taş kullan ya da taş satın alma penceresi
		RollRequest = { Rate = 2, Burst = 4 }, -- Soul roll (çoklu roll tek istek)
		SoulRequest = { Rate = 4, Burst = 8 }, -- Soul kuşanma / slottan çıkarma / güçlendirme
		SoulCast = { Rate = 5, Burst = 10 }, -- run'da Q / ulti (beklemeyi sunucu tutar)
		EquipmentRequest = { Rate = 8, Burst = 16 }, -- chest açma, ekipman kuşanma / yükseltme / satma
		ShopRequest = { Rate = 2, Burst = 4 }, -- satın alma penceresi
		TestGrant = { Rate = 2, Burst = 4 }, -- test paneli (sadece test edenler)
		TreeRequest = { Rate = 4, Burst = 8 }, -- pasif ağaçta düğüm açma
		WeaponRequest = { Rate = 3, Burst = 6 }, -- lobide silah kuşanma
		DailyRequest = { Rate = 2, Burst = 5 }, -- günlük ödül ve görev ödülü alma
		CommunityRequest = { Rate = 0.5, Burst = 4 }, -- ödül kodu ve topluluk ödülü (kod denemeyi yavaşlatır)
		AchievementRequest = { Rate = 3, Burst = 8 }, -- başarım ödülü alma
		MapSelect = { Rate = 3, Burst = 6 }, -- lobide harita seçimi
		RoomSelect = { Rate = 4, Burst = 8 }, -- oda penceresinde harita / zorluk seçimi
		ZoneTeleport = { Rate = 1, Burst = 3 }, -- lobide menü düğmesiyle bölgeye ışınlanma
		RoomStart = { Rate = 2, Burst = 4 }, -- oda penceresinde Başlat / İptal
		EndlessSpeedVote = { Rate = 2, Burst = 4 }, -- Endless Night x2 hız oyu (aç / kapat)
		ReturnToLobby = { Rate = 1, Burst = 3 }, -- run sonu "Lobiye dön"
		ClientErrors = { Rate = 0.5, Burst = 3 }, -- istemci hata paketi (istemci ClientSendInterval'den sık göndermez)
		ErrorLogRequest = { Rate = 1, Burst = 3 }, -- test paneli: hata özeti
		TrainingRequest = { Rate = 5, Burst = 10 }, -- antrenman alanı: silah / Soul seçimi, kukla vursun, sıfırla, çık
		SettingsRequest = { Rate = 5, Burst = 12 }, -- Ayarlar ekranı ("Varsayılana dön" hepsini birden yollar)
		TutorialRequest = { Rate = 2, Burst = 4 }, -- rehber düğmeleri (bedava roll, portala git, geç)
	},
	ViolationWindow = 60,
	KickAfterViolations = 300,
	SpeedCheckInterval = 0.5,
	SpeedTolerance = 1.5,
	SpeedSlack = 4,
	SpeedStrikes = 3,
	TeleportDistance = 40,
	TeleportGrace = 2,
	TeleportRetries = 3,
	-- Test paneli: kişi hesabındaki oyunun sahibi her zaman açık; oyun grupta olduğu için ekibin
	-- hepsinin UserId'si burada olmalı.
	TesterUserIds = {
		11945372819, -- Efe (Awaake0)
		11945901759, -- Osman (TheKaminarii)
		9852112085, -- Ekin (Xaaos8)
	},
	-- true: test paneli ve hata kaydı herkese açık (herkes bedava sandık/altın alır). Sadece iç testte açın;
	-- betada ve yayında false kalır (docs/F4-6-kapsam.md).
	TestPanelForEveryone = false,
	-- Bir tıkta verilen: her nadirlikten sandık, roll bileti, altın, her nadirlikten Soul parçası, diriltme taşı
	TestGrants = { Chests = 5, Tickets = 10, Gold = 5000, Shards = 20, ReviveStones = 3, Weapons = 5 },
}

return settings
