--!strict
-- F4-4 Bloodshot (Rare): Cooldown sn'de bir en yakın düşmana Projectiles kadar kan mermisinden oluşan hızlı bir
-- seri atar (mermiler BurstInterval sn arayla, her biri o anki en yakın düşmana). Her isabet sahibini LifeSteal
-- kadar iyileştirir, saniyede en fazla LifeStealPerSecond. Evrimi: weapon_supernova.
-- Denge hedefi: Sv5 sürü DPS ~160. Değerler Ekin'in onayladığı başlangıç değerleri.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_bloodshot",
	DisplayNameKey = "Weapon.Bloodshot.Name",
	DescriptionKey = "Weapon.Bloodshot.Desc",
	ModelName = "Bloodshot",
	IconAssetId = "rbxassetid://0",
	IsStarter = false,
	MaxLevel = 5,
	Levels = {
		{
			Damage = 7,
			Cooldown = 1.5,
			Projectiles = 4,
			Range = 35,
			Pierce = 1,
			ProjectileSpeed = 90,
			BurstInterval = 0.08,
			LifeSteal = 0.5,
			LifeStealPerSecond = 4,
		},
		{
			Damage = 8,
			Cooldown = 1.5,
			Projectiles = 5,
			Range = 35,
			Pierce = 1,
			ProjectileSpeed = 90,
			BurstInterval = 0.08,
			LifeSteal = 0.5,
			LifeStealPerSecond = 4,
		},
		{
			Damage = 10,
			Cooldown = 1.4,
			Projectiles = 5,
			Range = 35,
			Pierce = 1,
			ProjectileSpeed = 90,
			BurstInterval = 0.08,
			LifeSteal = 0.5,
			LifeStealPerSecond = 4,
		},
		{
			Damage = 12,
			Cooldown = 1.3,
			Projectiles = 6,
			Range = 35,
			Pierce = 1,
			ProjectileSpeed = 90,
			BurstInterval = 0.08,
			LifeSteal = 0.5,
			LifeStealPerSecond = 4,
		},
		{
			Damage = 14,
			Cooldown = 1.2,
			Projectiles = 7,
			Range = 35,
			Pierce = 1,
			ProjectileSpeed = 90,
			BurstInterval = 0.08,
			LifeSteal = 0.5,
			LifeStealPerSecond = 4,
		},
	},
	EvolvesInto = "weapon_supernova",
}

return config
