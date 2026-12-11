--!strict
-- Run haritaları. Oyuncu lobide haritayı seçer (parti lideri seçer, parti onunla gider), run sunucusu
-- sadece o haritanın modelini Workspace'te tutar (diğerleri ServerStorage'da bekler; mobilde bellek).
-- Harita modeli (Kişi 3): Workspace'te ya da ServerStorage.<StorageName> altında `ModelName` adıyla.
-- İçinde aranan parçalar (adla, her derinlikte):
--   * Config/Lobby RunSpawnName ("PlayerSpawn"): oyuncuların run başında konduğu yer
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
	MobSpawnMaxDistance = 95, -- Config/Swarm DespawnDistance altında kalmalı
	Maps = {
		{
			Id = "map_endless_keep",
			NameKey = "Map.EndlessKeep.Name",
			ModelName = "EndlessKeep",
			WaveSet = "waves_endless_keep",
		},
		{
			Id = "map_moonlit_shrine",
			NameKey = "Map.MoonlitShrine.Name",
			ModelName = "MoonlitShrine",
			WaveSet = "waves_moonlit_shrine",
			Placeholder = { Origin = Vector3.new(0, 300, 4000), Size = 240 },
		},
	},
}

return settings
