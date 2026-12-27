--!strict
-- Longinus evrimi Divine Rupture (Ekin): daha uzağa gider; ulaştığı en uzak noktada ve oyuncuya döndüğünde sağa ve sola
-- birer kesik (mermi) atar. Kesik SlashRange kadar gider, değdiği herkesi deler. Evrim tek seviyedir (IsEvolution = true, MaxLevel = 1).
-- Denge (hesap: 31 stud yarıçapta 120 mob, bonussuz sürü DPS): ~695, alan dışına taşan yolu sayılmadan; tek hedef ~58.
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
			Damage = 62,
			Cooldown = 2.1,
			Projectiles = 1,
			Range = 60,
			Width = 7.5,
			ExtraDamage = 0.5,
			ProjectileSpeed = 75,
			SlashDamage = 22,
			SlashRange = 20,
			SlashWidth = 6,
		},
	},
}

return config
