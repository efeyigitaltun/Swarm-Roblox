--!strict
-- Cain & Abel evrimi Sin & Virtue (Ekin): koni barajı sürer; VolleyInterval sn'de bir VolleyDuration sn boyunca
-- baraj yerine çevreye 360 derece salvo yağar (0.1 sn'de bir VolleyCount mermi, VolleyDamage). Çevrede düşman yoksa
-- salvo bekler. Evrim tek seviyedir (IsEvolution = true, MaxLevel = 1).
-- Denge (hesap: 31 stud yarıçapta 120 mob, bonussuz sürü DPS): ~580 (Supernova ~460).
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_sin_virtue",
	DisplayNameKey = "Weapon.SinVirtue.Name",
	DescriptionKey = "Weapon.SinVirtue.Desc",
	ModelName = "SinVirtue",
	IconAssetId = "rbxassetid://0",
	Rarity = "Rare",
	IsStarter = false,
	IsEvolution = true,
	MaxLevel = 1,
	Levels = {
		{
			Damage = 17,
			Cooldown = 0.75,
			Projectiles = 9,
			Range = 30,
			Angle = 40,
			Pierce = 2,
			ProjectileSpeed = 110,
			BurstInterval = 0.07,
			VolleyInterval = 5,
			VolleyDuration = 1.5,
			VolleyCount = 10,
			VolleyDamage = 6.5,
		},
	},
}

return config
