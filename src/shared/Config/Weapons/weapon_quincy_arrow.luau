--!strict
-- Lichtpfeil / Işık Oku (Epic, Ekin; eski adı Quincy Arrow, iç kimlik aynı kaldı): bosslara burst için tek hedefli yüksek hasar. Cooldown sn'de bir Range içindeki
-- en yüksek canlı düşmana (boss varsa her zaman boss) hızlı bir ok atar. Ok yoldaki
-- diğer moblardan geçer, sadece hedefine vurur; sekmez.
-- ProjectileCount statı aynı hedefe ek ok ekler. Evrimi sonra belirlenecek.
-- Denge (tek hedef DPS, Sv1-5): ~36, 50, 67, 93, 130.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_quincy_arrow",
	DisplayNameKey = "Weapon.QuincyArrow.Name",
	DescriptionKey = "Weapon.QuincyArrow.Desc",
	ModelName = "QuincyArrow",
	IconAssetId = "rbxassetid://0",
	Rarity = "Epic", -- kart çerçevesinin rengi (Common, Uncommon, Rare, Epic)
	IsStarter = false,
	MaxLevel = 5,
	Levels = {
		{ Damage = 99, Cooldown = 2.5, Projectiles = 1, Range = 60, Pierce = 1, ProjectileSpeed = 140 },
		{ Damage = 132, Cooldown = 2.4, Projectiles = 1, Range = 60, Pierce = 1, ProjectileSpeed = 140 },
		{ Damage = 170.5, Cooldown = 2.3, Projectiles = 1, Range = 60, Pierce = 1, ProjectileSpeed = 140 },
		{ Damage = 220, Cooldown = 2.15, Projectiles = 1, Range = 60, Pierce = 1, ProjectileSpeed = 140 },
		{ Damage = 286, Cooldown = 2.0, Projectiles = 1, Range = 60, Pierce = 1, ProjectileSpeed = 140 },
	},
	EvolvesInto = "weapon_echo_arrow",
}

return config
