--!strict
-- Spear of Heaven evrimi Last Chance (Ekin): aynı dönüş; bu silahın öldürdüğü her düşman yarıçapı KillRadius stud büyütür,
-- en fazla KillRadiusMax (200 öldürme), run boyunca kalır.
-- Öldürmese de yarıçap RadiusPulse payıyla sürekli büyüyüp küçülür (Ekin: spiral gibi). Evrim tek seviyedir (IsEvolution = true, MaxLevel = 1).
-- Denge (hesap: 31 stud yarıçapta 120 mob, bonussuz sürü DPS): başta ~240, öldürdükçe ~550'ye çıkar (Desert Storm ~470).
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_last_chance",
	DisplayNameKey = "Weapon.LastChance.Name",
	DescriptionKey = "Weapon.LastChance.Desc",
	ModelName = "LastChance",
	IconAssetId = "rbxassetid://0",
	Rarity = "Uncommon",
	IsStarter = false,
	IsEvolution = true,
	MaxLevel = 1,
	Levels = {
		{
			Damage = 20, -- Ekin: alanı büyüyünce düşürüldü (26 -> 19); Spear Sv6'nın altında kalmasın (19 -> 20)
			Cooldown = 0.1,
			Projectiles = 1,
			Range = 9.5,
			OrbitSpeed = 1.4,
			KillRadius = 0.02,
			KillRadiusMax = 4,
			RadiusPulse = 0.3,
			RadiusPulseTime = 3,
		},
	},
}

return config
