--!strict
-- Lichtpfeil / Işık Oku (Epic, Ekin; eski adı Quincy Arrow, iç kimlik aynı kaldı): bosslara burst için tek hedefli yüksek hasar. Cooldown sn'de bir Range içindeki
-- en yüksek canlı düşmana (boss varsa her zaman boss) hızlı bir ok atar. Ok yoldaki
-- diğer moblardan geçer, sadece hedefine vurur; sekmez.
-- ProjectileCount statı aynı hedefe ek ok ekler. Evrimi sonra belirlenecek.
-- Denge (tek hedef DPS, Sv1-5): ~40, 55, 74, 102, 143. Ekin: yavaş ama sert (bekleme +1 sn, ok hasarı orantılı).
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
		{ Damage = 139, Cooldown = 3.5, Projectiles = 1, Range = 60, Pierce = 1, ProjectileSpeed = 140 },
		{ Damage = 187, Cooldown = 3.4, Projectiles = 1, Range = 60, Pierce = 1, ProjectileSpeed = 140 },
		{ Damage = 245, Cooldown = 3.3, Projectiles = 1, Range = 60, Pierce = 1, ProjectileSpeed = 140 },
		{ Damage = 322, Cooldown = 3.15, Projectiles = 1, Range = 60, Pierce = 1, ProjectileSpeed = 140 },
		{ Damage = 429, Cooldown = 3.0, Projectiles = 1, Range = 60, Pierce = 1, ProjectileSpeed = 140 },
	},
	EvolvesInto = "weapon_echo_arrow",
}

return config
