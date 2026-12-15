--!strict
-- Oyuncunun taban statları. Kart, ekipman ve Soul bonusları bunun üstüne eklenir (F1-8).
local Types = require(script.Parent.Parent.Types)

local base: Types.Stats = {
	MaxHealth = 100,
	Damage = 0, -- bonus çarpanı: 0.1 = +%10
	AttackSpeed = 0,
	MoveSpeed = 0,
	CritChance = 0.05,
	CritDamage = 1.5,
	DamageReduction = 0,
	PickupRange = 8,
	Luck = 0,
	ProjectileCount = 0,
	Area = 0,
	HealthRegen = 1 / 3, -- can/sn: kartsız taban yenileme, 3 sn'de 1 can (Ekin). Kart seçiminde durur.
	XpGain = 0, -- 0.06 = +%6 XP
	LifeSteal = 0,
	DodgeChance = 0,
	DamageReflect = 0,
	BossDamage = 0,
	Bounces = 0,
	GoldGain = 0,
}

return table.freeze(base)
