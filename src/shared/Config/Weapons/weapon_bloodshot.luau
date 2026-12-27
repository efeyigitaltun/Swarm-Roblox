--!strict
-- F4-4 Bloodshot (Rare): Cooldown sn'de bir en yakın düşmana Projectiles kadar kan mermisinden oluşan hızlı bir
-- seri atar (mermiler BurstInterval sn arayla, her biri o anki en yakın düşmana). Her isabet sahibini LifeSteal
-- kadar iyileştirir, saniyede en fazla LifeStealPerSecond. Evrimi: weapon_supernova.
-- Denge (tahmini sürü DPS Sv1-5): ~47/66/82/116/160. Hedef Sv5 ~160.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_bloodshot",
	DisplayNameKey = "Weapon.Bloodshot.Name",
	DescriptionKey = "Weapon.Bloodshot.Desc",
	ModelName = "Bloodshot",
	IconAssetId = "rbxassetid://0",
	Rarity = "Rare", -- kart çerçevesinin rengi (Common, Uncommon, Rare, Epic)
	IsStarter = false,
	MaxLevel = 6,
	Levels = {
		{
			Damage = 9.2,
			Cooldown = 1.5,
			Projectiles = 4,
			Range = 35,
			Pierce = 3,
			ProjectileSpeed = 90,
			BurstInterval = 0.08,
			LifeSteal = 0.5,
			LifeStealPerSecond = 4,
		},
		{
			Damage = 10.6,
			Cooldown = 1.5,
			Projectiles = 5,
			Range = 35,
			Pierce = 3,
			ProjectileSpeed = 90,
			BurstInterval = 0.08,
			LifeSteal = 0.5,
			LifeStealPerSecond = 4,
		},
		{
			Damage = 11.9,
			Cooldown = 1.4,
			Projectiles = 5,
			Range = 35,
			Pierce = 3,
			ProjectileSpeed = 90,
			BurstInterval = 0.08,
			LifeSteal = 0.5,
			LifeStealPerSecond = 4,
		},
		{
			Damage = 14.5,
			Cooldown = 1.3,
			Projectiles = 6,
			Range = 35,
			Pierce = 3,
			ProjectileSpeed = 90,
			BurstInterval = 0.08,
			LifeSteal = 0.5,
			LifeStealPerSecond = 4,
		},
		{
			Damage = 16.5,
			Cooldown = 1.2,
			Projectiles = 7,
			Range = 35,
			Pierce = 3,
			ProjectileSpeed = 90,
			BurstInterval = 0.08,
			LifeSteal = 0.5,
			LifeStealPerSecond = 4,
		},
		{
			Damage = 18.5,
			Cooldown = 1.15,
			Projectiles = 7,
			Range = 35,
			Pierce = 3,
			ProjectileSpeed = 90,
			BurstInterval = 0.08,
			LifeSteal = 0.5,
			LifeStealPerSecond = 4,
		},
	},
	EvolvesInto = "weapon_supernova",
}

return config
