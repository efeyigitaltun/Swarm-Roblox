--!strict
-- Cain & Abel (Rare, Ekin): ikili tabanca. Oyuncunun baktığı yöne, Angle derecelik koninin içine mermi yağdırır:
-- Cooldown sn'de bir Projectiles + ProjectileCount mermi, BurstInterval arayla (sırayla sol ve sağ tabancadan).
-- Konide düşman yoksa ateş etmez. Evrimi: weapon_sin_virtue.
-- Denge (hesap: 31 stud yarıçapta 120 mob, bonussuz sürü DPS): Sv1 ~77, Sv5 ~250 (Bloodshot ~60 / ~195).
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_cain_abel",
	DisplayNameKey = "Weapon.CainAbel.Name",
	DescriptionKey = "Weapon.CainAbel.Desc",
	ModelName = "CainAbel",
	IconAssetId = "rbxassetid://0",
	Rarity = "Rare",
	IsStarter = false,
	MaxLevel = 6,
	Levels = {
		{
			Damage = 8.5,
			Cooldown = 1,
			Projectiles = 5,
			Range = 26,
			Angle = 40,
			Pierce = 2,
			ProjectileSpeed = 100,
			BurstInterval = 0.07,
		},
		{
			Damage = 9.7,
			Cooldown = 1,
			Projectiles = 6,
			Range = 26,
			Angle = 40,
			Pierce = 2,
			ProjectileSpeed = 100,
			BurstInterval = 0.07,
		},
		{
			Damage = 10.8,
			Cooldown = 0.95,
			Projectiles = 7,
			Range = 27,
			Angle = 40,
			Pierce = 2,
			ProjectileSpeed = 100,
			BurstInterval = 0.07,
		},
		{
			Damage = 12,
			Cooldown = 0.9,
			Projectiles = 8,
			Range = 27,
			Angle = 40,
			Pierce = 2,
			ProjectileSpeed = 100,
			BurstInterval = 0.07,
		},
		{
			Damage = 14,
			Cooldown = 0.8,
			Projectiles = 8,
			Range = 28,
			Angle = 40,
			Pierce = 2,
			ProjectileSpeed = 100,
			BurstInterval = 0.07,
		},
		{
			Damage = 15.5,
			Cooldown = 0.75,
			Projectiles = 8,
			Range = 28,
			Angle = 40,
			Pierce = 2,
			ProjectileSpeed = 100,
			BurstInterval = 0.07,
		},
	},
	EvolvesInto = "weapon_sin_virtue",
}

return config
