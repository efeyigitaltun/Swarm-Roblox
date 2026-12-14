--!strict
-- Lobi: portallar ve run sunucusuna geçiş. Portala giren oyuncular (1..MaxPlayers) geri sayım
-- bitince tek bir TeleportAsync ile aynı ayrılmış (reserved) sunucuya gider.
-- Değerler başlangıç değeridir.
local Types = require(script.Parent.Parent.Types)

-- Yerleşim Osman'ın lobi haritasına göre (2026-12-14). Kuzey = -Z (kale içi, run), güney = +Z (giriş).
-- Ortada Merkez Avlu (0, 0, 0); kuzeyde Run Portalı ve önünde oda pedleri, güneyde doğma noktası,
-- güney yolunun iki yanında iki liderlik tablosu (Config/Leaderboard), batıda ve doğuda dörder bölge.
local settings: Types.LobbySettings = {
	-- Lobide doğma noktası (güney, Shoji kapı). Workspace.Lobby içinde bir SpawnLocation (Kişi 3'ün
	-- modeli) varsa o kullanılır; yoksa burada yer tutucu "LobbySpawn" kurulur. Lobideyken
	-- Workspace.Lobby dışındaki SpawnLocation'lar kapatılır (oyuncu hep güneyden girer, run'dan da buraya döner).
	SpawnPosition = Vector3.new(0, 0, 80),
	-- Run Portalı'nın önündeki oda pedleri (soldan sağa Normal, Hard, Insane). Her ped bir odadır:
	-- boş pede giren odanın sahibi olur, zorluğu ve haritayı oda penceresinde seçer (Easy dahil,
	-- odadakilerin hepsinin açtığı modlar). Difficulty sadece pedin varsayılanıdır: modu açmamış
	-- oyuncu pede girince oda açtığı en yüksek moda düşer.
	-- Kuzeydeki büyük kapı (Osman'ın modeli, bölge zone_run_gate) sadece görseldir.
	Portals = {
		{ Id = "portal_1", Position = Vector3.new(-23, 0, -36), Difficulty = "Normal" },
		{ Id = "portal_2", Position = Vector3.new(0, 0, -36), Difficulty = "Hard" },
		{ Id = "portal_3", Position = Vector3.new(23, 0, -36), Difficulty = "Insane" },
	},
	PortalRadius = 7,
	-- Lobideki bölgeler: oyuncu yuvarlağın içine girince bağlı ekran açılır, çıkınca kapanır. Kişi 3'ün
	-- modeli Workspace.Lobby.Zones.<Id> (Model ise kökü "Root") varsa yeri oradan alınır; yoksa
	-- Position'da yer tutucu disk çizilir. Ekranı olmayan bölgeler (dojo, heykeller, bahçe, kapı) şimdilik
	-- sadece işarettir.
	Zones = {
		-- Kuzey: Run Portalı (kapı). Ekranı yok; odalar önündeki pedlerde.
		{
			Id = "zone_run_gate",
			NameKey = "UI.Lobby.Zone.RunGate",
			Position = Vector3.new(0, 0, -60),
			Color = Color3.fromRGB(255, 110, 80),
		},
		-- Batı, kuzeyden güneye
		{
			Id = "zone_dojo",
			NameKey = "UI.Lobby.Zone.Dojo",
			Position = Vector3.new(-78, 0, -56),
			Color = Color3.fromRGB(90, 215, 200),
		},
		{
			Id = "zone_gacha",
			NameKey = "UI.Gacha.Open",
			Position = Vector3.new(-78, 0, -13),
			Color = Color3.fromRGB(140, 90, 255),
		},
		{
			Id = "zone_inventory",
			NameKey = "UI.Lobby.Zone.Inventory",
			Position = Vector3.new(-78, 0, 45),
			Color = Color3.fromRGB(60, 170, 255),
		},
		{
			Id = "zone_statues",
			NameKey = "UI.Lobby.Zone.Statues",
			Position = Vector3.new(-78, 0, 86),
			Color = Color3.fromRGB(120, 120, 120),
		},
		-- Doğu, kuzeyden güneye
		{
			Id = "zone_rewards",
			NameKey = "UI.Lobby.Zone.Rewards",
			Position = Vector3.new(78, 0, -56),
			Color = Color3.fromRGB(245, 80, 200),
		},
		{
			Id = "zone_shop",
			NameKey = "UI.Shop.Open",
			Position = Vector3.new(78, 0, -13),
			Color = Color3.fromRGB(240, 200, 70),
		},
		{
			Id = "zone_chests",
			NameKey = "UI.Lobby.Zone.Chests",
			Position = Vector3.new(78, 0, 45),
			Color = Color3.fromRGB(255, 160, 60),
		},
		{
			Id = "zone_afk",
			NameKey = "UI.Lobby.Zone.Afk",
			Position = Vector3.new(78, 0, 86),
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
	-- Run arenası: haritadaki bu adlı parça (ör. Workspace.Map.EndlessKeep.Spawns.PlayerSpawn). Run başında
	-- oyuncular buraya konur; lobide doğulmasın diye SpawnLocation ise kapatılır. Yoksa dünya merkezi.
	RunSpawnName = "PlayerSpawn",
}

return settings
