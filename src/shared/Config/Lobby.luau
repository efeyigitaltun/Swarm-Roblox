--!strict
-- Lobi: portallar ve run sunucusuna geçiş. Portala giren oyuncular (1..MaxPlayers) geri sayım
-- bitince tek bir TeleportAsync ile aynı ayrılmış (reserved) sunucuya gider.
-- Değerler başlangıç değeridir.
local Types = require(script.Parent.Parent.Types)

-- Yerleşim Osman'ın Kasumi lobi haritasına göre (maps/KasumiLobby.rbxm, 2026-12-21 güncellemesi). Kuzey = -Z (Run
-- kapısı), güney = +Z (Shoji giriş kapısı). Ortada Merkez Avlu (0, 0, 0); kuzeyde kapının önünde haritanın
-- çizili üç oda pedi, güneyde doğma noktası, batıda ve doğuda binalar (bölgeler). Bölge yerleri Osman'ın
-- haritadaki "Use | ..." işaretleri (binaların önü).
local settings: Types.LobbySettings = {
	-- Lobi haritası: Workspace kökündeki bu adlı Model (Kişi 3, elle konur). Lobide içindeki SpawnLocation'lar
	-- Workspace.Lobby'dekiler gibi lobi doğma noktası sayılır. Run sunucusunda harita ve istemci mesh modülü
	-- açılışta silinir (14.700 parça run'da yüklü kalmasın).
	MapModelName = "Kasumi",
	-- İstemcide haritanın binalarını EditableMesh ile kuran ModuleScript (ReplicatedStorage.<ad>; Osman'ın
	-- KasumiLobby_Meshes.rbxm). Yoksa harita parçalarla görünür.
	MapClientModule = "HanamiGeometry",
	-- Haritanın içine yazılmış tabelalar (TextLabel.Text ve ProximityPrompt.ActionText) -> metin anahtarı. İstemci
	-- (LanguageController) bunları oyuncunun dilinde çizer. Soldaki yazı haritadakiyle harfi harfine aynı olmalı;
	-- haritaya yeni tabela eklenince buraya da eklenir, yoksa her dilde haritadaki gibi görünür.
	MapSigns = {
		["HAYATTA KALMA"] = "UI.Lobby.Sign.Survival",
		["MOB AVLAMA"] = "UI.Lobby.Sign.MobHunt",
		["Dojoda antrenman yap"] = "UI.Lobby.Sign.TrainHint",
		["Sonsuz Kale’ye gir"] = "UI.Lobby.Sign.KeepHint",
		["Günlük ödülünü al"] = "UI.Lobby.Sign.RewardHint",
		["GÜNLÜK GÖREVLER"] = "UI.Lobby.Sign.DailyQuests",
		["ANTRENMAN DOJOSU"] = "UI.Lobby.Sign.Dojo",
		["SOUL TAPINAĞI"] = "UI.Lobby.Sign.SoulTemple",
		["KART & ENVANTER"] = "UI.Lobby.Sign.Inventory",
		["ÖDÜLLER"] = "UI.Lobby.Sign.Rewards",
		["GÜNLÜK"] = "UI.Lobby.Sign.Daily",
		["KOD"] = "UI.Lobby.Sign.Code",
		["HAFTALIK"] = "UI.Lobby.Sign.Weekly",
		["MAĞAZA"] = "UI.Lobby.Sign.Shop",
		["SANDIK AÇMA"] = "UI.Lobby.Sign.Chests",
		["SONSUZ KALE"] = "UI.Lobby.Sign.EndlessKeep",
		["SOSYAL BAHÇE"] = "UI.Lobby.Sign.Garden",
		["1–4 OYUNCU"] = "UI.Lobby.Sign.Players",
		["AY KILICI"] = "UI.Lobby.Sign.MoonBlade",
		["REHBER"] = "UI.Lobby.Sign.Guide",
		["Zorluk seç"] = "UI.Lobby.Sign.SelectDifficulty",
	} :: { [string]: string },
	-- Lobide doğma noktası (güney, Shoji kapı). Workspace.Lobby içinde bir SpawnLocation (Kişi 3'ün
	-- modeli) varsa o kullanılır; yoksa burada yer tutucu "LobbySpawn" kurulur. Lobideyken
	-- Workspace.Lobby dışındaki SpawnLocation'lar kapatılır (oyuncu hep güneyden girer, run'dan da buraya döner).
	SpawnPosition = Vector3.new(0, 0.6, 168), -- haritanın KasumiSpawn'ı; harita yoksa yer tutucu burada
	-- Lobide taban yürüme hızı (stud/sn; Efe: lobide hızlı olsun). MoveSpeed statı bunun üstüne eklenir.
	-- Run'daki hız ayrıdır: Config/StatRules BaseWalkSpeed (16).
	WalkSpeed = 32,
	-- Run Portalı'nın önündeki oda pedleri (soldan sağa Easy, Normal, Hard, Insane; haritanın Run modelindeki
	-- EASY/NORMAL/HARD/INSANE pedleri, 2026-12-21 güncellemesi). Her ped bir odadır:
	-- boş pede giren odanın sahibi olur, zorluğu ve haritayı oda penceresinde seçer (Easy dahil,
	-- odadakilerin hepsinin açtığı modlar). Difficulty sadece pedin varsayılanıdır: modu açmamış
	-- oyuncu pede girince oda açtığı en yüksek moda düşer.
	-- Kuzeydeki büyük kapı (Osman'ın Hydra kapısı) sadece görseldir; bölgesi yok (yazısı orta pedin yazısıyla çakışıyordu). Pedler haritada çizili
	-- (çap ~7.9, aralık 12.3): yarıçap 4'ten büyük olursa odalar üst üste biner.
	Portals = {
		{ Id = "portal_1", Position = Vector3.new(-6.2, 0.4, -125), Difficulty = "Normal" },
		{ Id = "portal_2", Position = Vector3.new(6.2, 0.4, -125), Difficulty = "Hard" },
		{ Id = "portal_3", Position = Vector3.new(18.5, 0.4, -125), Difficulty = "Insane" },
		{ Id = "portal_4", Position = Vector3.new(-18.5, 0.4, -125), Difficulty = "Easy" },
	},
	PortalRadius = 4,
	-- Lobideki bölgeler: oyuncu yuvarlağın içine girince bağlı ekran açılır, çıkınca kapanır. Kişi 3'ün
	-- modeli Workspace.Lobby.Zones.<Id> (Model ise kökü "Root") varsa yeri oradan alınır; yoksa
	-- Position'da yer tutucu disk çizilir. Ekranı olmayan bölgeler (dojo, heykeller, bahçe, kapı) şimdilik
	-- sadece işarettir.
	Zones = {
		-- Batı, kuzeyden güneye
		{
			Id = "zone_dojo",
			NameKey = "UI.Lobby.Zone.Dojo",
			Position = Vector3.new(-128.3, 1.6, -79),
			Color = Color3.fromRGB(90, 215, 200),
		},
		{
			Id = "zone_gacha",
			NameKey = "UI.Gacha.Open",
			Position = Vector3.new(-131.1, 1.6, -1.4),
			Color = Color3.fromRGB(140, 90, 255),
		},
		{
			Id = "zone_inventory",
			NameKey = "UI.Lobby.Zone.Inventory",
			Position = Vector3.new(-125.6, 1.6, 76.8),
			Color = Color3.fromRGB(60, 170, 255),
		},
		{
			Id = "zone_statues",
			NameKey = "UI.Lobby.Zone.Statues",
			Position = Vector3.new(-75, 0.4, 115),
			Color = Color3.fromRGB(120, 120, 120),
		},
		-- Doğu, kuzeyden güneye
		{
			Id = "zone_rewards",
			NameKey = "UI.Lobby.Zone.Rewards",
			Position = Vector3.new(129.2, 1.6, -79.3),
			Color = Color3.fromRGB(245, 80, 200),
		},
		{
			Id = "zone_shop",
			NameKey = "UI.Shop.Open",
			Position = Vector3.new(133.1, 1.6, -1.5),
			Color = Color3.fromRGB(240, 200, 70),
		},
		{
			Id = "zone_chests",
			NameKey = "UI.Lobby.Zone.Chests",
			Position = Vector3.new(123, 1.6, 76.4),
			Color = Color3.fromRGB(255, 160, 60),
		},
		{
			Id = "zone_afk",
			NameKey = "UI.Lobby.Zone.Afk",
			Position = Vector3.new(71.4, 0.4, 160.7),
			Color = Color3.fromRGB(215, 215, 215),
		},
	},
	ZoneRadius = 6,
	ZoneLabelHeight = 6, -- yer tutucu bölgenin adı zeminden bu kadar yukarıda (stud)
	PortalPrompt = false, -- true: dolu odaya girmek için etkileşim tuşu (PC: E, telefon: dokun); false = alana girmek yeter
	PortalPromptHold = 0,
	MaxPlayers = 4,
	MinPlayers = 1,
	Countdown = 10,
	FullCountdown = 3,
	TeleportRetries = 3,
	RunWaitTime = 20,
	InviteTimeout = 30,
	PartyRequestLimit = 6,
	PartyRequestWindow = 3,
	ResultScreenTime = 10,
	ReviveShieldTime = 2, -- dirilen oyuncu bu süre hasar almaz (Efe: 2 sn)
	SpawnShieldTime = 6, -- run başında arenaya konan oyuncu (telefonda harita yüklenirken takılıp ölmesin)
	FallRecoverDepth = 40, -- run'da doğma noktasının bu kadar altına düşen oyuncu arenaya geri konur
	-- Herkes düşünce run hemen bitmez: bu kadar sn içinde biri dirilirse devam eder (tek kişilik run'da da).
	ReviveWindow = 8,
	-- Ölü oyuncunun diriltme taşı satın alma penceresi açıkken diriltme / yenilgi ekranı sayacı durur:
	-- en fazla bu kadar sn (pencere açık unutulursa run sonsuza kadar beklemesin).
	RevivePromptHold = 60,
	-- Satın aldıktan sonra makbuz gelip oyuncu dirilene kadar sayaç en fazla bu kadar sn daha durur.
	ReviveReceiptWait = 15,
	-- Dirilme yeri: mob kalabalığının içinde doğulmasın. Takım arkadaşının (yoksa düşülen yerin)
	-- çevresindeki halkalarda (stud) ve mob alanına yayılmış GridxGrid noktada aranır; bu yarıçap
	-- (stud) içinde en az mob olan nokta seçilir.
	ReviveSafeRadius = 30,
	ReviveSearchRings = { 25, 50, 80 },
	ReviveSearchGrid = 7,
	-- Mob alanının kenarına bu kadar stud'dan yakın yerde dirilinmez (köşede sıkışma, Efe).
	ReviveEdgeMargin = 40,
	-- Ortadan uzaklık cezası: alanın kenarı bu kadar mob sayılır (ortadaki 0); köşe yerine ortaya yakın
	-- boş yer seçilir.
	ReviveCenterWeight = 4,
	-- Run arenası: haritadaki bu adlı parça (ör. Workspace.Map.EndlessKeep.Spawns.PlayerSpawn). Run başında
	-- oyuncular buraya konur; lobide doğulmasın diye SpawnLocation ise kapatılır. Yoksa dünya merkezi.
	RunSpawnName = "PlayerSpawn",
}

return settings
