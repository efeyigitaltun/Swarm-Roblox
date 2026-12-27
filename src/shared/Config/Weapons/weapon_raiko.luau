--!strict
-- Hornet evrimi Raiko (Ekin): zehirli füzeatar. Füzeler en yakın düşmanlara uçar, ilk çarptığında Area yarıçapında patlar
-- (Damage) ve patlamanın değdiği herkesi zehirler. Füzeler sekmez. Evrim tek seviyedir (IsEvolution = true, MaxLevel = 1).
-- Denge (hesap: 31 stud yarıçapta 120 mob, bonussuz sürü DPS): ~650, zehir dahil (Blossom Ring ~680); tek hedef ~114 (Echo Arrow ~128).
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_raiko",
	DisplayNameKey = "Weapon.Raiko.Name",
	DescriptionKey = "Weapon.Raiko.Desc",
	ModelName = "Raiko",
	IconAssetId = "rbxassetid://0",
	Rarity = "Epic",
	IsStarter = false,
	IsEvolution = true,
	MaxLevel = 1,
	Levels = {
		{
			Damage = 84,
			Cooldown = 1.8,
			Projectiles = 2,
			Range = 50,
			Area = 7,
			ProjectileSpeed = 75,
			DotPerSecond = 19.5,
			DotDuration = 4,
		},
	},
}

return config
