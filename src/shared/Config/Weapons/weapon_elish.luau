--!strict
-- Enuma evrimi Elish (Ekin): aynı hızlı saplama; her saplamada mızrağın ucundan haritanın sonuna kadar giden bir lazer çıkar
-- (BeamRange 340 = bütün harita; yolundaki herkesi deler). Lazerin geçtiği yerde TrailDuration sn iz kalır: üstündeki
-- düşman HitInterval'da bir TrailDamage alır (kesişen izler üst üste binmez). Evrim tek seviyedir (IsEvolution = true, MaxLevel = 1).
-- Denge (hesap: 31 stud yarıçapta 120 mob, bonussuz sürü DPS): ~900; tek hedef ~154 (Echo Arrow ~126).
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
			Damage = 55,
			Cooldown = 0.36,
			Projectiles = 1,
			Range = 18,
			ActivateRange = 36, -- Ekin: Range'in 2 katı; aradaki düşmana saplama yetişmez, lazer vurur
			Width = 5.5,
			ExtraDamage = 0.5,
			BeamDamage = 32,
			BeamRange = 340,
			BeamWidth = 2.5,
			TrailDuration = 1.5,
			TrailDamage = 4.5,
			HitInterval = 0.3,
		},
	},
}

return config
