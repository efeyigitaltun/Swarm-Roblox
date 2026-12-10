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
	AnimationDistance = 40,
	MaxProjectiles = 300,
	DefaultWeapon = "weapon_kunai",
}

return settings
