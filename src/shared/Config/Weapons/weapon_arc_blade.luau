--!strict
-- F1-2 Yay Kılıcı: oyuncunun baktığı yöne 120° yay şeklinde alan vuruşu.
-- Seviye arttıkça yay genişler (Range) ve hızlanır (Cooldown düşer). Evrimi: weapon_moon_slash.
-- Değerler başlangıç değeridir, dengeyi Kişi 2 ayarlar.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_arc_blade",
	DisplayNameKey = "Weapon.ArcBlade.Name",
	DescriptionKey = "Weapon.ArcBlade.Desc",
	ModelName = "ArcBlade",
	IconAssetId = "rbxassetid://0",
	IsStarter = true,
	MaxLevel = 5,
	-- Projectiles bu silahta kullanılmaz; Range = yayın yarıçapı (stud), Angle = yayın açısı (derece).
	Levels = {
		{ Damage = 12, Cooldown = 1.4, Projectiles = 1, Range = 8, Angle = 120 },
		{ Damage = 14, Cooldown = 1.3, Projectiles = 1, Range = 9, Angle = 120 },
		{ Damage = 17, Cooldown = 1.2, Projectiles = 1, Range = 10, Angle = 120 },
		{ Damage = 20, Cooldown = 1.1, Projectiles = 1, Range = 11, Angle = 120 },
		{ Damage = 24, Cooldown = 1.0, Projectiles = 1, Range = 12, Angle = 120 },
	},
	EvolvesInto = "weapon_moon_slash",
}

return config
