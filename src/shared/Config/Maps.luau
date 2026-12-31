--!strict
-- Run haritaları. Oyuncu lobide haritayı seçer (parti lideri seçer, parti onunla gider), run sunucusu
-- sadece o haritanın modelini Workspace'te tutar (diğerleri ServerStorage'da bekler; mobilde bellek).
-- Harita modeli (Kişi 3): Workspace'te ya da ServerStorage.<StorageName> altında `ModelName` adıyla.
-- İçinde aranan parçalar (adla, her derinlikte):
--   * Config/Lobby RunSpawnName ("PlayerSpawn"): oyuncuların run başında konduğu yer (PlayerSpawnAtCenter
--     açıksa run başında mob alanının ortasına taşınır)
--   * MobSpawnName ("MobSpawn"): mob doğma noktaları (birden çok). Yoksa moblar oyuncunun etrafında
--     bir halkada doğar (Config/Swarm SpawnRadius*). Noktalar oyuncudan SpawnRadiusMin..MobSpawnMaxDistance
--     uzaklıkta seçilir; duvarlı haritada moblar duvarın dışında doğmasın diye kullanın.
--   * BossSpawnName ("BossSpawn"): boss doğma noktası. Yoksa mob gibi doğar.
-- Model yoksa ve Placeholder verilmişse düz bir yer tutucu arena kurulur (test için).
-- Dalgaları ve bossları Kişi 2 haritanın WaveSet'inde ayarlar.
local Types = require(script.Parent.Parent.Types)

local settings: Types.MapSettings = {
	Default = "map_endless_keep",
	StorageName = "Maps",
	MobSpawnName = "MobSpawn",
	BossSpawnName = "BossSpawn",
	-- Mob alanı: haritada bu adlı görünmez bir parça (XZ kutusu) varsa moblar onun içinde kalır;
	-- yoksa haritanın MobArea değeri kullanılır. Parçada Round = true niteliği varsa alan dairedir
	-- (çapı parçanın kısa kenarı; yuvarlak arenada moblar ve XP orb'ları köşelerde ulaşılmaz kalmasın).
	MobAreaName = "MobArea",
	-- true: oyuncular run'da haritanın ortasında (mob alanının merkezi) doğar; PlayerSpawn oraya taşınır.
	-- false: PlayerSpawn'ın haritadaki yeri kullanılır.
	PlayerSpawnAtCenter = true,
	MobSpawnMaxDistance = 95, -- Config/Swarm DespawnDistance altında kalmalı
	Maps = {
		{
			Id = "map_endless_keep",
			NameKey = "Map.EndlessKeep.Name",
			ModelName = "EndlessKeep",
			WaveSet = "waves_endless_keep",
			-- Arenanın duvarları (ArenaV2.Bounds) x -121..127, z -121..121; birkaç stud içeride.
			MobArea = { Center = Vector3.new(3, 0, 0), Size = Vector3.new(236, 0, 234) },
			-- maps/EndlessKeep.rbxm'deki modelin pivotu: model taşınırsa mob alanı onunla kayar.
			ModelPivot = Vector3.new(5002.248, -3, -5000),
		},
		{
			Id = "map_moonlit_shrine",
			-- Kızıl Gelgit (Osman, 2026-12-31): eski yer tutucu Moonlit Shrine'ın yerine geldi. ID ve dalga
			-- tablosu aynı kaldı (ID yayınlandıktan sonra değişmez). Kurulumu: maps/README.md.
			NameKey = "Map.CrimsonTide.Name",
			ModelName = "CrimsonTide",
			WaveSet = "waves_moonlit_shrine",
			Placeholder = { Origin = Vector3.new(0, 300, 4000), Size = 240 },
		},
	},
}

return settings
