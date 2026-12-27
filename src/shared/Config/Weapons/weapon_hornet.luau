--!strict
-- Hornet (Epic, Ekin): en yakın düşmanlara diken fırlatır. Diken Pierce düşmanı deler (Sv1: 3) ve hepsini zehirler
-- (DotDuration sn, saniyede DotPerSecond; üst üste binmez, süresi yenilenir). Evrimi: weapon_raiko.
-- Denge (hesap: 31 stud yarıçapta 120 mob, bonussuz sürü DPS): Sv1 ~50, Sv5 ~230, zehir dahil (Petal Blades ~80 / ~245, Lichtpfeil ~21 / ~73).
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_hornet",
	DisplayNameKey = "Weapon.Hornet.Name",
	DescriptionKey = "Weapon.Hornet.Desc",
	ModelName = "Hornet",
	IconAssetId = "rbxassetid://0",
	Rarity = "Epic",
	IsStarter = false,
	MaxLevel = 6,
	Levels = {
		{
			Damage = 17.5,
			Cooldown = 1.6,
			Projectiles = 1,
			Range = 40,
			Pierce = 3,
			ProjectileSpeed = 85,
			DotPerSecond = 6.5,
			DotDuration = 3,
		},
		{
			Damage = 20.5,
			Cooldown = 1.55,
			Projectiles = 1,
			Range = 42,
			Pierce = 4,
			ProjectileSpeed = 85,
			DotPerSecond = 7.5,
			DotDuration = 3,
		},
		{
			Damage = 24,
			Cooldown = 1.45,
			Projectiles = 1,
			Range = 44,
			Pierce = 5,
			ProjectileSpeed = 90,
			DotPerSecond = 9.5,
			DotDuration = 3.5,
		},
		{
			Damage = 20.5,
			Cooldown = 1.5,
			Projectiles = 2,
			Range = 45,
			Pierce = 4,
			ProjectileSpeed = 90,
			DotPerSecond = 11,
			DotDuration = 3.5,
		},
		{
			Damage = 27,
			Cooldown = 1.4,
			Projectiles = 2,
			Range = 45,
			Pierce = 4,
			ProjectileSpeed = 95,
			DotPerSecond = 13,
			DotDuration = 4,
		},
		{
			Damage = 30,
			Cooldown = 1.35,
			Projectiles = 2,
			Range = 45,
			Pierce = 4,
			ProjectileSpeed = 95,
			DotPerSecond = 14.5,
			DotDuration = 4,
		},
	},
	EvolvesInto = "weapon_raiko",
}

return config
