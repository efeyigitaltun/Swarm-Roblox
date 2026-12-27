--!strict
-- Enuma (Legendary, Ekin): en yakın düşmana hızlı hızlı saplanıp çıkar; Range uzunluğunda, Width genişliğindeki hattaki
-- herkese vurur. Ek saplama (ProjectileCount) sıradaki en yakın düşmana gider. Evrimi: weapon_elish.
-- Denge (hesap: 31 stud yarıçapta 120 mob, bonussuz sürü DPS): Sv1 ~70, Sv5 ~300; tek hedef ~25 / ~85.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_enuma",
	DisplayNameKey = "Weapon.Enuma.Name",
	DescriptionKey = "Weapon.Enuma.Desc",
	ModelName = "Enuma",
	IconAssetId = "rbxassetid://0",
	Rarity = "Legendary",
	IsStarter = false,
	MaxLevel = 5,
	Levels = {
		{ Damage = 14, Cooldown = 0.55, Projectiles = 1, Range = 14, Width = 4, ExtraDamage = 0.5 },
		{ Damage = 17, Cooldown = 0.52, Projectiles = 1, Range = 14, Width = 4, ExtraDamage = 0.5 },
		{ Damage = 22, Cooldown = 0.48, Projectiles = 1, Range = 15, Width = 4.5, ExtraDamage = 0.5 },
		{ Damage = 27, Cooldown = 0.44, Projectiles = 1, Range = 15, Width = 5, ExtraDamage = 0.5 },
		{ Damage = 34, Cooldown = 0.4, Projectiles = 1, Range = 16, Width = 5.5, ExtraDamage = 0.5 },
	},
	EvolvesInto = "weapon_elish",
}

return config
