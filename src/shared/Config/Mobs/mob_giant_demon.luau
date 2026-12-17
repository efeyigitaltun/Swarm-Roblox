--!strict
-- F1-7 Giant Demon: tank. Yavaş, canı yüksek, temas hasarı yüksek, itilemez (Unpushable: kalabalıkta diğer
-- moblar onu itemez, o diğerlerini kenara iter). Davranış modülü yok: düz kovalar.
-- Değerler başlangıç değeridir, dengeyi Kişi 2 ayarlar.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.MobConfig = {
	Id = "mob_giant_demon",
	ModelName = "GiantDemon",
	MaxHealth = 60, -- Ekin: 80 -> 60; geç oyunda dakika çarpanıyla ~130
	MoveSpeed = 6,
	ContactDamage = 15,
	HitboxRadius = 2.5, -- izgara hücresi (5) en fazla 2.5 yarıçapa izin veriyor
	XpDrop = 12,
	GoldDrop = 2,
	Unpushable = true,
}

return config
