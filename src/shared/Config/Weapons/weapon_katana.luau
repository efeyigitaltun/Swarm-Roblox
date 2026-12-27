--!strict
-- F1-2 Katana: oyuncunun baktığı yöne 110° yay şeklinde alan vuruşu.
-- Seviye arttıkça yay genişler (Range) ve hızlanır (Cooldown düşer). Evrimi: weapon_moon_slash.
-- Denge (tek hedef DPS, Sv1-5): 10, 13, 17, 23, 30. Sürüde (120 mob, 300 rastgele dizilim ortalaması) Sv5 ~114.
-- Değerler başlangıç değeridir, dengeyi Kişi 2 ayarlar.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_katana",
	DisplayNameKey = "Weapon.Katana.Name",
	DescriptionKey = "Weapon.Katana.Desc",
	ModelName = "Katana",
	IconAssetId = "rbxassetid://0",
	Rarity = "Common", -- kart çerçevesinin rengi (Common, Uncommon, Rare, Epic)
	IsStarter = true,
	MaxLevel = 6,
	-- Projectiles bu silahta kullanılmaz; Range = yayın yarıçapı (stud), Angle = yayın açısı (derece).
	Levels = {
		{ Damage = 15.7, Cooldown = 1.3, Projectiles = 1, Range = 7.5, Angle = 110 },
		{ Damage = 19.4, Cooldown = 1.25, Projectiles = 1, Range = 7.5, Angle = 110 },
		{ Damage = 24.2, Cooldown = 1.2, Projectiles = 1, Range = 8, Angle = 110 },
		{ Damage = 30.3, Cooldown = 1.1, Projectiles = 1, Range = 8, Angle = 110 },
		{ Damage = 36.3, Cooldown = 1.0, Projectiles = 1, Range = 8.5, Angle = 110 },
		{ Damage = 42, Cooldown = 0.95, Projectiles = 1, Range = 8.8, Angle = 110 },
	},
	EvolvesInto = "weapon_moon_slash",
}

return config
