--!strict
-- F1-4 evrimi Storm Cloud: weapon_thunderbolt 5. seviyeye gelince buna dönüşür (Ekin'in tarifi): 4 bulut.
-- Her bulut oyuncunun çevresindeki (WanderRadius) rastgele bir düşmanın üstüne uçar (CloudSpeed) ve ona
-- Thunderbolt'un zincirleme yıldırımını düşürür (en fazla StrikeInterval saniyede bir), sonra yeni hedef seçer.
-- Evrim tek seviyedir: evrimden sonra seviye almaz, kart havuzundan çıkar (IsEvolution = true, MaxLevel = 1).
-- Denge (120 mobluk test alanında ölçülen sürü DPS'i): ~290. Uncommon evo hedefi ~290.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_storm_cloud",
	DisplayNameKey = "Weapon.StormCloud.Name",
	DescriptionKey = "Weapon.StormCloud.Desc",
	ModelName = "StormCloud",
	IconAssetId = "rbxassetid://0",
	Rarity = "Uncommon", -- kart çerçevesinin rengi (Common, Uncommon, Rare, Epic)
	IsStarter = false,
	IsEvolution = true,
	MaxLevel = 1,
	Levels = {
		{
			Damage = 32,
			Cooldown = 0.1, -- bulut güncelleme aralığı; asıl saldırı hızı StrikeInterval
			Projectiles = 4, -- bulut sayısı
			Range = 9, -- bulut hedefin bu kadar yakınına gelince çakar
			StrikeInterval = 2.11,
			Chains = 5,
			ChainRange = 12,
			ChainDamageMultiplier = 0.92,
			WanderRadius = 25,
			CloudSpeed = 22,
		},
	},
}

return config
