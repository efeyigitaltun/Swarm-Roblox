--!strict
-- F1-7 Tiny Spider: hızlı koşucu, sürü halinde gelir (PackSize tanesi aynı noktada doğar), canı düşük.
-- Davranış modülü yok: düz kovalar. Değerler başlangıç değeridir, dengeyi Kişi 2 ayarlar.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.MobConfig = {
	Id = "mob_tiny_spider",
	ModelName = "TinySpider",
	MaxHealth = 6,
	MoveSpeed = 14, -- Ekin: 15 -> 14 (oyuncunun taban yürüme hızı 16)
	ContactDamage = 3,
	HitboxRadius = 0.9,
	XpDrop = 1,
	GoldDrop = 0,
	PackSize = 8,
}

return config
