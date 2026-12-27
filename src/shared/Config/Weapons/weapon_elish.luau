--!strict
-- Enuma evrimi Elish (Ekin): aynı hızlı saplama; her saplamada mızrağın ucundan haritanın sonuna kadar giden bir lazer çıkar
-- (BeamRange 340 = bütün harita; yolundaki herkesi deler). Evrim tek seviyedir (IsEvolution = true, MaxLevel = 1).
-- Denge (hesap: 31 stud yarıçapta 120 mob, bonussuz sürü DPS): ~750; tek hedef ~134 (Echo Arrow ~126).
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_elish",
	DisplayNameKey = "Weapon.Elish.Name",
	DescriptionKey = "Weapon.Elish.Desc",
	ModelName = "Elish",
	IconAssetId = "rbxassetid://0",
	Rarity = "Legendary",
	IsStarter = false,
	IsEvolution = true,
	MaxLevel = 1,
	Levels = {
		{
			Damage = 48,
			Cooldown = 0.36,
			Projectiles = 1,
			Range = 18,
			Width = 5.5,
			ExtraDamage = 0.5,
			BeamDamage = 28,
			BeamRange = 340,
			BeamWidth = 2.5,
		},
	},
}

return config
