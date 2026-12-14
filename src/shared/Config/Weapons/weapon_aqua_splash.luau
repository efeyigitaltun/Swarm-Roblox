--!strict
-- F2-4 Aqua Splash (Uncommon): en yakın düşmana doğru yerde ilerleyen su dalgası. Dalga deler, değdiği
-- her mobu bir kez vurur ve dalga yönünde iter (Knockback; bosslar ve Giant Demon itilmez).
-- Projectiles = dalga sayısı: 2 dalga = biri ileri biri geri; ProjectileCount statı dalgaları eşit açılarla çoğaltır.
-- Range = dalganın gittiği mesafe, Width = dalga genişliği, ProjectileSpeed = dalga hızı (stud/sn).
-- Denge hedefi: Sv5 sürü DPS ~130 (120 mobluk test alanı). Değerler Ekin'in onayladığı başlangıç değerleri.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_aqua_splash",
	DisplayNameKey = "Weapon.AquaSplash.Name",
	DescriptionKey = "Weapon.AquaSplash.Desc",
	ModelName = "AquaSplash",
	IconAssetId = "rbxassetid://0",
	IsStarter = false,
	MaxLevel = 5,
	Levels = {
		{ Damage = 10, Cooldown = 2.0, Projectiles = 1, Range = 25, Width = 8, Knockback = 5, ProjectileSpeed = 30 },
		{ Damage = 13, Cooldown = 2.0, Projectiles = 1, Range = 25, Width = 10, Knockback = 5, ProjectileSpeed = 30 },
		{ Damage = 16, Cooldown = 2.0, Projectiles = 2, Range = 25, Width = 10, Knockback = 5, ProjectileSpeed = 30 },
		{ Damage = 20, Cooldown = 1.7, Projectiles = 2, Range = 25, Width = 12, Knockback = 5, ProjectileSpeed = 30 },
		{ Damage = 25, Cooldown = 1.7, Projectiles = 2, Range = 30, Width = 12, Knockback = 8, ProjectileSpeed = 30 },
	},
}

return config
