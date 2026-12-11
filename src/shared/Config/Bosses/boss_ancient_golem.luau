--!strict
-- YER TUTUCU ana boss (Kişi 2 gerçeğini yazana kadar run akışını denemek için).
-- Taş Golem'in saldırılarını kullanır, daha güçlüdür. Ölünce run kazanılır.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.BossConfig = {
	Id = "boss_ancient_golem",
	DisplayNameKey = "Boss.AncientGolem.Name",
	ModelName = "Boss_AncientGolem",
	Kind = "MainBoss",
	MaxHealth = 8000,
	MoveSpeed = 8,
	ContactDamage = 20,
	HitboxRadius = 6,
	XpDrop = 150,
	GoldDrop = 100,
	ChestDrops = 3,
	Attacks = {
		{ Id = "slam", Cooldown = 5, Damage = 30, Range = 16, Telegraph = 1.2 },
		{ Id = "charge", Cooldown = 8, Damage = 35, Range = 45, Telegraph = 1 },
	},
	Phases = {
		{ HealthPercent = 1, MoveSpeedMultiplier = 1, Attacks = { "slam", "charge" } },
		{ HealthPercent = 0.4, MoveSpeedMultiplier = 1.4, Attacks = { "slam", "charge" } },
	},
}

return config
