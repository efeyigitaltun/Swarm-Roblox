--!strict
-- 2. harita, tüylü yumrukçu: yakın dövüş. Oyuncuyu kovalar; TriggerRange kadar yaklaşınca durup PunchInterval
-- saniyede bir, sırayla sağ ve sol yumruk atar. Davranış: src/server/Mobs/mob_hairy_brawler.luau
-- Değerler başlangıç değeridir, dengeyi Kişi 2 ayarlar.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.MobConfig = {
	Id = "mob_hairy_brawler",
	ModelName = "HairyBrawler",
	MaxHealth = 45,
	MoveSpeed = 9,
	ContactDamage = 0, -- hasarını yumrukla verir
	HitboxRadius = 1.8,
	XpDrop = 4,
	GoldDrop = 1,
	Params = {
		TriggerRange = 4.5, -- oyuncuya bu kadar yaklaşınca yumruğa başlar (stud, mob merkezinden); istemci de bunu okur
		-- İki yumruk arası (sn). Attack animasyonu iki yumruğu birlikte içerir ve 1.5 sn'ye göre hazırlandı:
		-- burası değişirse animasyon da yeniden hazırlanmalı.
		PunchInterval = 1.5,
		PunchWindup = 0.43, -- kurulma: animasyonun başından yumruğun değdiği ana kadar (sn); kaçma süresi
		PunchReach = 5.5, -- yumruk değdiği anda oyuncu bundan uzaktaysa ıska (stud)
		PunchDamage = 8,
	},
}

return config
