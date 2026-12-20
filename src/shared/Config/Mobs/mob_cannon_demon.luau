--!strict
-- F1-7 Cannon Demon: menzilli. Hep en uzak atış mesafesinde (FireRange) kalmaya çalışır: oyuncu yaklaşırsa geri
-- çekilir, uzaklaşırsa takip eder. FireInterval saniyede bir top atar. Davranış: src/server/Mobs/mob_cannon_demon.luau
-- Değerler başlangıç değeridir, dengeyi Kişi 2 ayarlar.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.MobConfig = {
	Id = "mob_cannon_demon",
	ModelName = "CannonDemon",
	MaxHealth = 30,
	MoveSpeed = 7, -- Ekin: 7.5 -> 7
	ContactDamage = 4,
	HitboxRadius = 1.6,
	XpDrop = 3,
	GoldDrop = 1,
	Params = {
		FireRange = 30, -- en uzak atış mesafesi; mob bu mesafeyi korumaya çalışır (stud)
		FireInterval = 3, -- iki atış arası (sn)
		BallSpeed = 25, -- top hızı (stud/sn); oyuncudan (16) hızlı, yana adım atarak kaçılır
		BallRange = 40, -- topun gidebileceği en uzak mesafe (stud)
		BallDamage = 10,
		BallRadius = 1.5, -- topun yarıçapı (stud)
	},
}

return config
