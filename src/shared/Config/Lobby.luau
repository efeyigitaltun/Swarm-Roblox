--!strict
-- Lobi: portallar ve run sunucusuna geçiş. Portala giren oyuncular (1..MaxPlayers) geri sayım
-- bitince tek bir TeleportAsync ile aynı ayrılmış (reserved) sunucuya gider.
-- Değerler başlangıç değeridir.
local Types = require(script.Parent.Parent.Types)

local settings: Types.LobbySettings = {
	-- Her zorluk modu için bir portal. Oyuncu (ve partisinin hepsi) modu açmış olmalı.
	Portals = {
		{ Id = "portal_1", Position = Vector3.new(-30, 0, -30), Difficulty = "Easy" },
		{ Id = "portal_2", Position = Vector3.new(-10, 0, -30), Difficulty = "Normal" },
		{ Id = "portal_3", Position = Vector3.new(10, 0, -30), Difficulty = "Hard" },
		{ Id = "portal_4", Position = Vector3.new(30, 0, -30), Difficulty = "Insane" },
	},
	PortalRadius = 7,
	-- Lobideki bölgeler: oyuncu yuvarlağın içine girince ekran açılır, çıkınca kapanır. Sağdaki menü
	-- düğmesi oyuncuyu bölgeye ışınlar. Kişi 3'ün modeli Workspace.Lobby.Zones.<Id> (Model ise kökü
	-- "Root") varsa yeri oradan alınır; yoksa Position'da yer tutucu disk çizilir.
	-- Portal sırasının iki ucunda: solda Soul Çağırma, sağda Mağaza (portallarla aynı hizada, 20 stud ara).
	Zones = {
		{
			Id = "zone_gacha",
			NameKey = "UI.Gacha.Open",
			Position = Vector3.new(-50, 0, -30),
			Color = Color3.fromRGB(140, 90, 255),
		},
		{
			Id = "zone_shop",
			NameKey = "UI.Shop.Open",
			Position = Vector3.new(50, 0, -30),
			Color = Color3.fromRGB(230, 170, 50),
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
	ReviveShieldTime = 5, -- dirilen oyuncu kalkıp kaçabilsin (3 sn kısa geliyordu)
	SpawnShieldTime = 6, -- run başında arenaya konan oyuncu (telefonda harita yüklenirken takılıp ölmesin)
	FallRecoverDepth = 40, -- run'da doğma noktasının bu kadar altına düşen oyuncu arenaya geri konur
	-- Herkes düşünce run hemen bitmez: bu kadar sn içinde biri dirilirse devam eder (tek kişilik run'da da).
	ReviveWindow = 8,
	-- Run arenası: haritadaki bu adlı parça (ör. Workspace.Map.EndlessKeep.Spawns.PlayerSpawn). Run başında
	-- oyuncular buraya konur; lobide doğulmasın diye SpawnLocation ise kapatılır. Yoksa dünya merkezi.
	RunSpawnName = "PlayerSpawn",
}

return settings
