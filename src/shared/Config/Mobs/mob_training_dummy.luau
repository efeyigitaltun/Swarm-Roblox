--!strict
-- Lobideki antrenman kuklası (Config/Training, TrainingService). Hiçbir dalgada yoktur: kıpırdamaz,
-- vurmaz, ölmez (canı kullanılmaz). Burada sadece HitboxRadius'u denge açısından önemlidir.
-- Model: Workspace.Lobby.TrainingArena > Dummy (Kişi 3); yoksa sunucu yer tutucu kukla kurar.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.MobConfig = {
	Id = "mob_training_dummy",
	ModelName = "TrainingDummy",
	MaxHealth = 1,
	MoveSpeed = 0,
	ContactDamage = 0,
	HitboxRadius = 1.5,
	XpDrop = 0,
	GoldDrop = 0,
	Unpushable = true,
}

return config
