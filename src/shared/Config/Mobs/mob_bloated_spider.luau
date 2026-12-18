--!strict
-- F1-7 Bloated Spider: kovalar; oyuncuya TriggerRange kadar yaklaşınca durur, FuseTime saniye görünür uyarı
-- verir (şişme halkası), sonra ExplosionRadius içindeki oyunculara hasar verip patlar. Patlayınca ödül
-- (XP/altın) vermez; patlamadan önce öldürülürse normal ödül verir.
-- Davranış: src/server/Mobs/mob_bloated_spider.luau. Değerler başlangıç değeridir, dengeyi Kişi 2 ayarlar.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.MobConfig = {
	Id = "mob_bloated_spider",
	ModelName = "BloatedSpider",
	MaxHealth = 21,
	MoveSpeed = 13, -- Ekin: 14 -> 13
	ContactDamage = 0, -- hasarını patlamayla verir
	HitboxRadius = 1.8,
	XpDrop = 5,
	GoldDrop = 1,
	Params = {
		TriggerRange = 5, -- oyuncuya bu kadar yaklaşınca fitil başlar (stud, mob merkezinden)
		FuseTime = 0.6, -- uyarı süresi (sn)
		ExplosionRadius = 8, -- patlama alanı (stud)
		ExplosionDamage = 21,
	},
}

return config
