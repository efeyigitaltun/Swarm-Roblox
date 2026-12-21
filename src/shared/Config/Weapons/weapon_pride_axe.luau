--!strict
-- F2-5 evrimi Pride Axe: weapon_sun_axe 5. seviyede buna dönüşür. Baktığı yöne uzun ateş çizgisi atar, çizgi
-- Delay sn sonra boydan boya patlar (Damage), sonra Duration sn yanar (HitInterval'da bir BurnDamage).
-- Denge hedefi: Rare evo ~350.
-- Ekin: "Pride" kill aldıkça güçlenir: öldürdüğü her mob hasarını %0.03 artırır, en fazla %10.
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
			Range = 28, -- Ekin: 20 -> 28
			Width = 5.5, -- Ekin: 4 -> 5.5
			Delay = 0.5,
			BurnDamage = 15.8,
			Duration = 3,
			KillDamageBonus = 0.0003, -- Ekin: öldürdüğü her mob hasarı %0.03 artırır
			KillDamageBonusMax = 0.1, -- en fazla %10 (~334 öldürme), run boyunca kalır
			HitInterval = 0.5,
		},
	},
}

return config
