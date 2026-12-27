--!strict
-- Quincy Arrow evrimi Echo Arrow (Epic, Ekin): Quincy Arrow gibi en yüksek canlı düşmana (boss önce) tek ok;
-- ok sadece hedefine vurur. İsabetten Delay sn sonra aynı hedefe VolleyDamage kadar yankı vuruşu iner
-- (hasarın yarısı; hedef o arada öldüyse boşa gider).
-- Evrim tek seviyedir (IsEvolution = true, MaxLevel = 1). Denge: tek hedef DPS ~126, vuruş başına 480 (Quincy Sv5 ~73).
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_echo_arrow",
	DisplayNameKey = "Weapon.EchoArrow.Name",
	DescriptionKey = "Weapon.EchoArrow.Desc",
	ModelName = "EchoArrow",
	IconAssetId = "rbxassetid://0",
	Rarity = "Epic", -- kart çerçevesinin rengi (Common, Uncommon, Rare, Epic)
	IsStarter = false,
	IsEvolution = true,
	MaxLevel = 1,
	Levels = {
		{
			Damage = 320, -- Ekin: 330 -> 470 -> 400 -> 320
			Cooldown = 3.8, -- Ekin: charge daha uzun (1.8 -> 2.8 -> 3.8)
			Projectiles = 1,
			Range = 65,
			Pierce = 1,
			ProjectileSpeed = 160,
			VolleyDamage = 160, -- yankı vuruşu (165 -> 235 -> 200 -> 160)
			Delay = 0.6, -- isabetten yankıya (sn)
		},
	},
	EvolvesInto = nil,
}

return config
