--!strict
-- Quincy Arrow evrimi Echo Arrow (Epic, Ekin): Quincy Arrow gibi en yüksek canlı düşmana (boss önce) tek ok;
-- ok sadece hedefine vurur. İsabetten Delay sn sonra aynı hedefe VolleyDamage kadar yankı vuruşu iner
-- (hasarın yarısı; hedef o arada öldüyse boşa gider).
-- Evrim tek seviyedir (IsEvolution = true, MaxLevel = 1). Denge: tek hedef DPS ~250, vuruş başına ~705 (Quincy Sv5 ~143).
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
			Damage = 470, -- Ekin: yavaş ama sert (330 -> 470)
			Cooldown = 2.8, -- 1.8 -> 2.8
			Projectiles = 1,
			Range = 65,
			Pierce = 1,
			ProjectileSpeed = 160,
			VolleyDamage = 235, -- yankı vuruşu (165 -> 235)
			Delay = 0.6, -- isabetten yankıya (sn)
		},
	},
	EvolvesInto = nil,
}

return config
