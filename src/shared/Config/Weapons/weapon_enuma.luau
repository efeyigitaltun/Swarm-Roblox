--!strict
-- Enuma (Legendary, Ekin): en yakın düşmana hızlı hızlı saplanıp çıkar; Range uzunluğunda, Width genişliğindeki hattaki
-- herkese vurur. Ek saplama (ProjectileCount) sıradaki en yakın düşmana gider. Evrimi: weapon_elish.
-- Denge (hesap: 31 stud yarıçapta 120 mob, bonussuz sürü DPS): Sv1 ~75, Sv5 ~340; tek hedef ~29 / ~97.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_enuma",
	DisplayNameKey = "Weapon.Enuma.Name",
	DescriptionKey = "Weapon.Enuma.Desc",
	ModelName = "Enuma",
	IconAssetId = "rbxassetid://0",
	Rarity = "Legendary",
	IsStarter = false,
	MaxLevel = 6,
	Levels = {
		{ Damage = 16, Cooldown = 0.55, Projectiles = 1, Range = 14, Width = 4, ExtraDamage = 0.5 },
		{ Damage = 20, Cooldown = 0.52, Projectiles = 1, Range = 14, Width = 4, ExtraDamage = 0.5 },
		{ Damage = 25, Cooldown = 0.48, Projectiles = 1, Range = 15, Width = 4.5, ExtraDamage = 0.5 },
		{ Damage = 31, Cooldown = 0.44, Projectiles = 1, Range = 15, Width = 5, ExtraDamage = 0.5 },
		{ Damage = 39, Cooldown = 0.4, Projectiles = 1, Range = 16, Width = 5.5, ExtraDamage = 0.5 },
		{ Damage = 45, Cooldown = 0.38, Projectiles = 1, Range = 16.5, Width = 5.5, ExtraDamage = 0.5 },
	},
	EvolvesInto = "weapon_elish",
}

return config
