--!strict
-- Yeni hesabın başlangıcı ve profil sınırları. Değerler başlangıç değeridir.
local Types = require(script.Parent.Parent.Types)

local settings: Types.AccountSettings = {
	-- Plan: yeni hesap 3 basic silahla başlar: kunai, katana, shuriken.
	-- (katana PR #20 ile eklenir; hangisi önce birleşirse diğeri bu satırı günceller.)
	StartingWeapons = { "weapon_kunai", "weapon_shuriken" },
	StartingEquippedWeapon = "weapon_kunai",
	-- 5.000 item, 200 satın alma ve 60 Soul ile profil ~0.42 MB (DataStore sınırı 4 MB, %11).
	MaxItems = 5000,
}

return settings
