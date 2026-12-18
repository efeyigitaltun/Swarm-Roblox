--!strict
-- F4-4 evrimi Supernova: weapon_bloodshot 5. seviyede buna dönüşür. Cooldown sn'de bir, Range içindeki rastgele
-- Projectiles kadar düşmanın yanında kandan yıldız şeklinde top çıkar; toplar Delay sn sonra patlar ve Area
-- yarıçapında Damage alan hasarı verir. Patlamanın vurduğu her mob Bloodshot gibi can çalar.
-- Evrim tek seviyedir: evrimden sonra seviye almaz, kart havuzundan çıkar (IsEvolution = true, MaxLevel = 1).
-- Denge hedefi: Rare evo ~350.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_supernova",
	DisplayNameKey = "Weapon.Supernova.Name",
	DescriptionKey = "Weapon.Supernova.Desc",
	ModelName = "Supernova",
	IconAssetId = "rbxassetid://0",
	Rarity = "Rare", -- kart çerçevesinin rengi (Common, Uncommon, Rare, Epic)
	IsStarter = false,
	IsEvolution = true,
	MaxLevel = 1,
	Levels = {
		{
			Damage = 60.7,
			Cooldown = 1.5,
			Projectiles = 3,
			Range = 25,
			Area = 4,
			Delay = 0.8,
			LifeSteal = 0.5,
			LifeStealPerSecond = 4,
		},
	},
}

return config
