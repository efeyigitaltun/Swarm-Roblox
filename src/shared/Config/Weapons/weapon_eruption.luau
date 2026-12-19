--!strict
-- Lava Staff evrimi Eruption (Rare, Ekin): Lava Staff gibi rastgele düşmanlara lav topu. Top varınca Area yarıçapında
-- patlar (Damage), Duration sn yanan birikinti bırakır (HitInterval sn'de bir BurnDamage) ve çevreye SplitCount
-- parça saçar. Parçalar Delay sn sonra 4-6 stud ötede SplitArea yarıçapında patlar (VolleyDamage), birikinti bırakmaz.
-- Evrim tek seviyedir (IsEvolution = true, MaxLevel = 1). Denge hedefi: kalabalıkta Lava Staff Sv5'in ~1,5 katı.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_eruption",
	DisplayNameKey = "Weapon.Eruption.Name",
	DescriptionKey = "Weapon.Eruption.Desc",
	ModelName = "Eruption",
	IconAssetId = "rbxassetid://0",
	Rarity = "Rare", -- kart çerçevesinin rengi (Common, Uncommon, Rare, Epic)
	IsStarter = false,
	IsEvolution = true,
	MaxLevel = 1,
	Levels = {
		{
			Damage = 22,
			Cooldown = 1.3,
			Projectiles = 3,
			Range = 30,
			Area = 5.5,
			ProjectileSpeed = 45,
			BurnDamage = 2.8,
			HitInterval = 0.5,
			Duration = 1.5,
			SplitCount = 4,
			SplitArea = 3,
			VolleyDamage = 6.6, -- parça başına (Ekin: 10 -> 6; +%10 silah artışıyla 6.6)
			Delay = 0.4, -- parçanın uçuş süresi (sn)
		},
	},
	EvolvesInto = nil,
}

return config
