--!strict
-- Longinus (Legendary, Ekin): mızrak oyuncunun baktığı yöne Range kadar fırlar, yolundaki herkesi deler ve oyuncuya döner;
-- dönüşte aynı hasarı bir daha verir. Width = vuruş genişliği (Area statı genişliği büyütür). Evrimi: weapon_divine_rupture.
-- Denge (hesap: 31 stud yarıçapta 120 mob, bonussuz sürü DPS): Sv1 ~73, Sv5 ~290 (Petal Blades ~245); tek hedef Sv5 ~52.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_longinus",
	DisplayNameKey = "Weapon.Longinus.Name",
	DescriptionKey = "Weapon.Longinus.Desc",
	ModelName = "Longinus",
	IconAssetId = "rbxassetid://0",
	Rarity = "Legendary",
	IsStarter = false,
	MaxLevel = 5,
	Levels = {
		{
			Damage = 26,
			Cooldown = 2.6,
			Projectiles = 1,
			Range = 24,
			Width = 4,
			ExtraDamage = 0.5,
			ProjectileSpeed = 60,
		},
		{
			Damage = 31,
			Cooldown = 2.5,
			Projectiles = 1,
			Range = 25,
			Width = 4,
			ExtraDamage = 0.5,
			ProjectileSpeed = 60,
		},
		{
			Damage = 37,
			Cooldown = 2.3,
			Projectiles = 1,
			Range = 27,
			Width = 4.5,
			ExtraDamage = 0.5,
			ProjectileSpeed = 60,
		},
		{
			Damage = 42,
			Cooldown = 2.15,
			Projectiles = 1,
			Range = 28,
			Width = 4.5,
			ExtraDamage = 0.5,
			ProjectileSpeed = 60,
		},
		{ Damage = 52, Cooldown = 2, Projectiles = 1, Range = 30, Width = 5, ExtraDamage = 0.5, ProjectileSpeed = 60 },
	},
	EvolvesInto = "weapon_divine_rupture",
}

return config
