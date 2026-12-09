--!strict
-- ŞABLON: yeni boss için kopyalayın, adını boss'un ID'si yapın (boss_xxx.luau).
-- Her Attacks[i].Id için src/server/Bosses/<aynı id>.luau içinde bir fonksiyon olmalı.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.BossConfig = {
	Id = "boss_template",
	DisplayNameKey = "Boss.Template.Name",
	ModelName = "BossTemplate",
	Kind = "MidBoss",
	MaxHealth = 2000,
	MoveSpeed = 8,
	ContactDamage = 15,
	HitboxRadius = 4,
	XpDrop = 50,
	GoldDrop = 25,
	ChestDrops = 2,
	Attacks = {
		{ Id = "slam", Cooldown = 6, Damage = 25, Range = 12, Telegraph = 1 },
	},
	Phases = {
		{ HealthPercent = 1, MoveSpeedMultiplier = 1, Attacks = { "slam" } },
	},
}

return config
