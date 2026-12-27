--!strict
-- F2-4 Aqua Splash (Uncommon): en yakın düşmana doğru yerde ilerleyen su dalgası. Dalga deler, değdiği
-- her mobu bir kez vurur ve dalga yönünde iter (Knockback; bosslar ve Giant Demon itilmez).
-- Projectiles = dalga sayısı: 2 dalga = biri ileri biri geri; ProjectileCount statı dalgaları eşit açılarla çoğaltır.
-- Range = dalganın gittiği mesafe, Width = dalga genişliği, ProjectileSpeed = dalga hızı (stud/sn).
-- Denge (120 mobluk test alanı, tahmini sürü DPS Sv1-5): ~30/40/78/109/154. Ekin: hasar ~+%21.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_aqua_splash",
	DisplayNameKey = "Weapon.AquaSplash.Name",
	DescriptionKey = "Weapon.AquaSplash.Desc",
	ModelName = "AquaSplash",
	IconAssetId = "rbxassetid://0",
	Rarity = "Uncommon", -- kart çerçevesinin rengi (Common, Uncommon, Rare, Epic)
	IsStarter = false,
	MaxLevel = 6,
	Levels = {
		{ Damage = 15.5, Cooldown = 2.4, Projectiles = 1, Range = 18, Width = 5, Knockback = 5, ProjectileSpeed = 30 },
		{ Damage = 17, Cooldown = 2.4, Projectiles = 1, Range = 18, Width = 6, Knockback = 5, ProjectileSpeed = 30 },
		{ Damage = 18.5, Cooldown = 2.4, Projectiles = 2, Range = 18, Width = 6, Knockback = 5, ProjectileSpeed = 30 },
		{ Damage = 21.5, Cooldown = 2.2, Projectiles = 2, Range = 20, Width = 6, Knockback = 5, ProjectileSpeed = 30 },
		{ Damage = 26, Cooldown = 2.2, Projectiles = 2, Range = 20, Width = 7, Knockback = 8, ProjectileSpeed = 30 },
		{ Damage = 30, Cooldown = 2.1, Projectiles = 2, Range = 21, Width = 7, Knockback = 8, ProjectileSpeed = 30 },
	},
	EvolvesInto = "weapon_tsunami",
}

return config
