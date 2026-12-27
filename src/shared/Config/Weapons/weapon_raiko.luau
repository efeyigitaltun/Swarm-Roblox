--!strict
-- Hornet evrimi Raiko (Ekin): zehirli füzeatar. Füzeler en yakın düşmana uçar, ilk çarptığında Area yarıçapında patlar
-- (Damage) ve patlamanın değdiği herkesi zehirler. Füzeler sekmez. Evrim tek seviyedir (IsEvolution = true, MaxLevel = 1).
-- Denge (hesap: 31 stud yarıçapta 120 mob, bonussuz sürü DPS): ~420-460, zehir dahil; tek hedef ~106 (Echo Arrow 160).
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
			Damage = 78,
			Cooldown = 1.8,
			Projectiles = 2,
			Range = 50,
			Area = 6,
			ProjectileSpeed = 75,
			DotPerSecond = 18,
			DotDuration = 4,
		},
	},
}

return config
