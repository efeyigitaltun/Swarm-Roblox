--!strict
-- Swarm motorunun genel ayarları. Performans bütçesi CLAUDE.md'de.
local Types = require(script.Parent.Parent.Types)

local settings: Types.SwarmSettings = {
	TickRate = 15,
	MaxMobs = 150,
	SpawnRadiusMin = 45,
	SpawnRadiusMax = 60,
	DespawnDistance = 110,
	ContactRange = 1.5,
	ContactDamageInterval = 1,
	GridCellSize = 5,
	SeparationStrength = 1,
	SeparationIterations = 3,
	DefaultWaveSet = "waves_test",
	MaxRenderedMobs = 120,
	MinRenderedMobs = 40,
	QualityLowFps = 28,
	QualityHighFps = 45,
	QualityStep = 10,
	QualityCheckInterval = 2,
	RenderRefreshInterval = 0.2,
	AnimationDistance = 30,
	MaxAnimatedMobs = 16,
	MaxProjectiles = 300,
	DefaultWeapon = "weapon_kunai",
	MainBossStopsWaves = true,
	-- Ara boss doğunca bu kadar sn dalga mobu doğuş hızı bu katla çarpılır (Ekin: 30 sn, %50 yavaş).
	MidBossSpawnSlowdown = { Duration = 30, RateMultiplier = 0.5 },
	-- Oyuncu sayısına göre (1, 2, 3, 4 oyuncu). Başlangıç değerleri, dengeyi Kişi 2 ayarlar.
	PlayerScaling = {
		MobHealth = { 1, 1.5, 2, 2.5 },
		BossHealth = { 1, 1.8, 2.6, 3.4 },
		SpawnRate = { 1, 1.4, 1.8, 2.2 },
		MaxAlive = { 1, 1.3, 1.6, 1.9 },
	},
}

return settings
