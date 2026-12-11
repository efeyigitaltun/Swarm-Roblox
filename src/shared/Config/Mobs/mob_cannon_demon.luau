--!strict
-- F1-7 Cannon Demon: menzilli. Oyuncuyla MinRange-PreferredRange arasında mesafe korur (çok yakınsa geri
-- çekilir), FireInterval saniyede bir oyuncuya yavaş bir top atar. Davranış: src/server/Mobs/mob_cannon_demon.luau
-- Değerler başlangıç değeridir, dengeyi Kişi 2 ayarlar.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.MobConfig = {
	Id = "mob_cannon_demon",
	ModelName = "CannonDemon",
	MaxHealth = 30,
	MoveSpeed = 7.5,
	ContactDamage = 4,
	HitboxRadius = 1.6,
	XpDrop = 3,
	GoldDrop = 1,
	Params = {
		PreferredRange = 22, -- bu mesafeden uzaksa yaklaşır (stud)
		MinRange = 14, -- bundan yakınsa geri çekilir (stud)
		FireRange = 30, -- oyuncu bu mesafedeyse ateş eder (stud)
		FireInterval = 3, -- iki atış arası (sn)
		BallSpeed = 22, -- top hızı (stud/sn); oyuncudan (16) hızlı, yana adım atarak kaçılır
		BallRange = 40, -- topun gidebileceği en uzak mesafe (stud)
		BallDamage = 10,
		BallRadius = 1.5, -- topun yarıçapı (stud)
	},
}

return config
