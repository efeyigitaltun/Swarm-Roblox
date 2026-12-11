--!strict
-- ÖRNEK mob: davranış modülü yok, en yakın oyuncuyu düz kovalar.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.MobConfig = {
	Id = "mob_slime",
	ModelName = "Mob_Slime",
	MaxHealth = 15,
	MoveSpeed = 9,
	ContactDamage = 4,
	HitboxRadius = 1.5,
	XpDrop = 1,
	GoldDrop = 0,
}

return config
