--!strict
-- ÖRNEK mob: davranış modülü var (src/server/Mobs/mob_dasher.luau), belirli aralıkla oyuncuya atılır.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.MobConfig = {
	Id = "mob_dasher",
	ModelName = "Mob_Dasher",
	MaxHealth = 25,
	MoveSpeed = 8,
	ContactDamage = 6,
	HitboxRadius = 1.5,
	XpDrop = 2,
	GoldDrop = 1,
	Params = {
		DashInterval = 4, -- saniye
		DashDuration = 0.5, -- saniye
		DashMultiplier = 3.5, -- atılma sırasında hız çarpanı
	},
}

return config
