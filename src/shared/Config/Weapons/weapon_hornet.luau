--!strict
-- Hornet (Epic, Ekin): en yakın düşmana diken fırlatır. Diken Pierce düşmanı deler (Sv1: 3) ve hepsini zehirler
-- (DotDuration sn, saniyede DotPerSecond; üst üste binmez, süresi yenilenir). Evrimi: weapon_raiko.
-- Denge (hesap: 31 stud yarıçapta 120 mob, bonussuz sürü DPS): Sv1 ~45, Sv5 ~200, zehir dahil (Petal Blades ~80 / ~245, Lichtpfeil ~21 / ~73).
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_hornet",
	DisplayNameKey = "Weapon.Hornet.Name",
	DescriptionKey = "Weapon.Hornet.Desc",
	ModelName = "Hornet",
	IconAssetId = "rbxassetid://0",
	Rarity = "Epic",
	IsStarter = false,
	MaxLevel = 5,
	Levels = {
		{
			Damage = 16,
			Cooldown = 1.6,
			Projectiles = 1,
			Range = 40,
			Pierce = 3,
			ProjectileSpeed = 85,
			DotPerSecond = 6,
			DotDuration = 3,
		},
		{
			Damage = 19,
			Cooldown = 1.55,
			Projectiles = 1,
			Range = 42,
			Pierce = 4,
			ProjectileSpeed = 85,
			DotPerSecond = 7,
			DotDuration = 3,
		},
		{
			Damage = 22,
			Cooldown = 1.45,
			Projectiles = 1,
			Range = 44,
			Pierce = 5,
			ProjectileSpeed = 90,
			DotPerSecond = 9,
			DotDuration = 3.5,
		},
		{
			Damage = 19,
			Cooldown = 1.5,
			Projectiles = 2,
			Range = 45,
			Pierce = 4,
			ProjectileSpeed = 90,
			DotPerSecond = 10,
			DotDuration = 3.5,
		},
		{
			Damage = 25,
			Cooldown = 1.4,
			Projectiles = 2,
			Range = 45,
			Pierce = 4,
			ProjectileSpeed = 95,
			DotPerSecond = 12,
			DotDuration = 4,
		},
	},
	EvolvesInto = "weapon_raiko",
}

return config
