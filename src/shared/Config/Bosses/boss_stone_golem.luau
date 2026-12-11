--!strict
-- ÖRNEK boss: iki fazlı ara boss. %50 canın altında hızlanır ve atılma saldırısını ekler.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.BossConfig = {
	Id = "boss_stone_golem",
	DisplayNameKey = "Boss.StoneGolem.Name",
	ModelName = "Boss_StoneGolem",
	Kind = "MidBoss",
	MaxHealth = 3000,
	MoveSpeed = 7,
	ContactDamage = 15,
	HitboxRadius = 5,
	XpDrop = 60,
	GoldDrop = 30,
	ChestDrops = 2,
	Attacks = {
		{ Id = "slam", Cooldown = 6, Damage = 25, Range = 14, Telegraph = 1.2 },
		{ Id = "charge", Cooldown = 9, Damage = 30, Range = 40, Telegraph = 1 },
	},
	Phases = {
		{ HealthPercent = 1, MoveSpeedMultiplier = 1, Attacks = { "slam" } },
		{ HealthPercent = 0.5, MoveSpeedMultiplier = 1.3, Attacks = { "slam", "charge" } },
	},
}

return config
