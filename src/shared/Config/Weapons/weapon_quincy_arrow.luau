--!strict
-- Lichtpfeil / Işık Oku (Epic, Ekin; eski adı Quincy Arrow, iç kimlik aynı kaldı): bosslara burst için tek hedefli yüksek hasar. Cooldown sn'de bir Range içindeki
-- en yüksek canlı düşmana (boss varsa her zaman boss) hızlı bir ok atar. Ok yoldaki
-- diğer moblardan geçer, sadece hedefine vurur; sekmez.
-- ProjectileCount statı aynı hedefe ek ok ekler. Evrimi sonra belirlenecek.
-- Denge (tek hedef DPS, Sv1-5): ~21, 29, 39, 53, 73. Ekin: charge daha uzun (+1 sn), hasar %15, sonra %20 az.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_quincy_arrow",
	DisplayNameKey = "Weapon.QuincyArrow.Name",
	DescriptionKey = "Weapon.QuincyArrow.Desc",
	ModelName = "QuincyArrow",
	IconAssetId = "rbxassetid://0",
	Rarity = "Epic", -- kart çerçevesinin rengi (Common, Uncommon, Rare, Epic)
	IsStarter = false,
	MaxLevel = 6,
	Levels = {
		{ Damage = 94, Cooldown = 4.5, Projectiles = 1, Range = 60, Pierce = 1, ProjectileSpeed = 140 },
		{ Damage = 127, Cooldown = 4.4, Projectiles = 1, Range = 60, Pierce = 1, ProjectileSpeed = 140 },
		{ Damage = 166, Cooldown = 4.3, Projectiles = 1, Range = 60, Pierce = 1, ProjectileSpeed = 140 },
		{ Damage = 219, Cooldown = 4.15, Projectiles = 1, Range = 60, Pierce = 1, ProjectileSpeed = 140 },
		{ Damage = 292, Cooldown = 4.0, Projectiles = 1, Range = 60, Pierce = 1, ProjectileSpeed = 140 },
		{ Damage = 345, Cooldown = 3.9, Projectiles = 1, Range = 60, Pierce = 1, ProjectileSpeed = 140 },
	},
	EvolvesInto = "weapon_echo_arrow",
}

return config
