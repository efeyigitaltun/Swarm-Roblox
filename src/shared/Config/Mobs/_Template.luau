--!strict
-- ŞABLON: yeni mob için kopyalayın, adını mob'un ID'si yapın (mob_xxx.luau).
-- Moblarda Humanoid yok: bu veri sunucuda tablo olarak yaşar, istemci ModelName'i havuzdan çizer.
-- Özel davranış gerekiyorsa src/server/Mobs/<aynı id>.luau ekleyin; yoksa düz kovalama kullanılır.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.MobConfig = {
	Id = "mob_template",
	ModelName = "MobTemplate",
	MaxHealth = 20,
	MoveSpeed = 10,
	ContactDamage = 5,
	HitboxRadius = 2,
	XpDrop = 1,
	GoldDrop = 0,
}

return config
