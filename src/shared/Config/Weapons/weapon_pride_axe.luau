--!strict
-- F2-5 evrimi Pride Axe: weapon_sun_axe 5. seviyede buna dönüşür. Baktığı yöne uzun ateş çizgisi atar, çizgi
-- Delay sn sonra boydan boya patlar (Damage), sonra Duration sn yanar (HitInterval'da bir BurnDamage).
-- Denge hedefi: Rare evo ~350.
-- Evrim tek seviyedir: evrimden sonra seviye almaz, kart havuzundan çıkar (IsEvolution = true, MaxLevel = 1).
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_pride_axe",
	DisplayNameKey = "Weapon.PrideAxe.Name",
	DescriptionKey = "Weapon.PrideAxe.Desc",
	ModelName = "PrideAxe",
	IconAssetId = "rbxassetid://0",
	Rarity = "Rare", -- kart çerçevesinin rengi (Common, Uncommon, Rare, Epic)
	IsStarter = false,
	IsEvolution = true,
	MaxLevel = 1,
	Levels = {
		{
			Damage = 105.6,
			Cooldown = 2.0,
			Projectiles = 1,
			Range = 20,
			Width = 4,
			Delay = 0.5,
			BurnDamage = 15.8,
			Duration = 3,
			HitInterval = 0.5,
		},
	},
}

return config
