--!strict
-- Longinus evrimi Divine Rupture (Ekin): daha uzağa gider; ulaştığı en uzak noktada ve oyuncuya döndüğünde sağa ve sola
-- birer kesik (mermi) atar. Kesik SlashRange kadar gider, değdiği herkesi deler. Evrim tek seviyedir (IsEvolution = true, MaxLevel = 1).
-- Denge (hesap: 31 stud yarıçapta 120 mob, bonussuz sürü DPS): ~930, alan dışına taşan yolu sayılmadan; tek hedef ~68.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_divine_rupture",
	DisplayNameKey = "Weapon.DivineRupture.Name",
	DescriptionKey = "Weapon.DivineRupture.Desc",
	ModelName = "DivineRupture",
	IconAssetId = "rbxassetid://0",
	Rarity = "Legendary",
	IsStarter = false,
	IsEvolution = true,
	MaxLevel = 1,
	Levels = {
		{
			Damage = 77,
			Cooldown = 2.1,
			Projectiles = 1,
			Range = 60,
			Width = 7.5,
			ExtraDamage = 0.5,
			ProjectileSpeed = 75,
			SlashDamage = 25,
			SlashRange = 32,
			SlashWidth = 9,
		},
	},
}

return config
