--!strict
-- Longinus (Legendary, Ekin): mızrak en yakın düşmana doğru Range kadar fırlar, yolundaki herkesi deler ve oyuncuya döner;
-- dönüşte aynı hasarı bir daha verir. Width = vuruş genişliği (Area statı genişliği büyütür). Evrimi: weapon_divine_rupture.
-- Denge (hesap: 31 stud yarıçapta 120 mob, bonussuz sürü DPS): Sv1 ~165, Sv5 ~460 (Petal Blades ~245); tek hedef Sv5 ~58.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_longinus",
	DisplayNameKey = "Weapon.Longinus.Name",
	DescriptionKey = "Weapon.Longinus.Desc",
	ModelName = "Longinus",
	IconAssetId = "rbxassetid://0",
	Rarity = "Legendary",
	IsStarter = false,
	MaxLevel = 6,
	Levels = {
		{
			Damage = 30,
			Cooldown = 2.6,
			Projectiles = 1,
			Range = 32,
			Width = 5.5,
			ExtraDamage = 0.5,
			ProjectileSpeed = 60,
		},
		{
			Damage = 36,
			Cooldown = 2.5,
			Projectiles = 1,
			Range = 33,
			Width = 5.5,
			ExtraDamage = 0.5,
			ProjectileSpeed = 60,
		},
		{
			Damage = 43,
			Cooldown = 2.3,
			Projectiles = 1,
			Range = 35,
			Width = 6,
			ExtraDamage = 0.5,
			ProjectileSpeed = 60,
		},
		{
			Damage = 48,
			Cooldown = 2.15,
			Projectiles = 1,
			Range = 37,
			Width = 6,
			ExtraDamage = 0.5,
			ProjectileSpeed = 60,
		},
		{
			Damage = 60,
			Cooldown = 2,
			Projectiles = 1,
			Range = 40,
			Width = 6.5,
			ExtraDamage = 0.5,
			ProjectileSpeed = 60,
		},
		{
			Damage = 68,
			Cooldown = 1.9,
			Projectiles = 1,
			Range = 42,
			Width = 6.5,
			ExtraDamage = 0.5,
			ProjectileSpeed = 60,
		},
	},
	EvolvesInto = "weapon_divine_rupture",
}

return config
