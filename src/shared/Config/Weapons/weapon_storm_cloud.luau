--!strict
-- F1-4 evrimi Storm Cloud: weapon_thunderbolt 5. seviyeye gelince buna dönüşür (Ekin'in tarifi).
-- Sıra (Efe'nin #31 modeli): thunderbolt 5 -> evrim -> 6 ... 10. Levels[1] evrim anı (1 bulut), Levels[2..6]
-- = seviye 6-10. Her seviye bir bulut daha ekler: evrim anı 1 bulut, 10. seviyede 6 bulut.
-- Her bulut oyuncunun çevresindeki (WanderRadius) rastgele bir düşmanın üstüne uçar (CloudSpeed) ve ona
-- Thunderbolt'un zincirleme yıldırımını düşürür (en fazla StrikeInterval saniyede bir), sonra yeni hedef seçer.
-- Evrimden sonra 5 seviye daha alır. IsEvolution = true olduğu için kart havuzunda çıkmaz.
-- Değerler başlangıç değeridir, dengeyi Kişi 2 ayarlar.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_storm_cloud",
	DisplayNameKey = "Weapon.StormCloud.Name",
	DescriptionKey = "Weapon.StormCloud.Desc",
	ModelName = "StormCloud",
	IconAssetId = "rbxassetid://0",
	IsStarter = false,
	IsEvolution = true,
	MaxLevel = 6,
	Levels = {
		{
			Damage = 14,
			Cooldown = 0.1, -- bulut güncelleme aralığı; asıl saldırı hızı StrikeInterval
			Projectiles = 1, -- bulut sayısı
			Range = 9, -- bulut hedefin bu kadar yakınına gelince çakar
			StrikeInterval = 1.0,
			Chains = 4,
			ChainRange = 11,
			ChainDamageMultiplier = 0.92,
			WanderRadius = 25,
			CloudSpeed = 22,
		},
		{
			Damage = 14,
			Cooldown = 0.1, -- bulut güncelleme aralığı; asıl saldırı hızı StrikeInterval
			Projectiles = 2, -- bulut sayısı
			Range = 9, -- bulut hedefin bu kadar yakınına gelince çakar
			StrikeInterval = 1.6,
			Chains = 4,
			ChainRange = 11,
			ChainDamageMultiplier = 0.92,
			WanderRadius = 25,
			CloudSpeed = 22,
		},
		{
			Damage = 15,
			Cooldown = 0.1, -- bulut güncelleme aralığı; asıl saldırı hızı StrikeInterval
			Projectiles = 3, -- bulut sayısı
			Range = 9, -- bulut hedefin bu kadar yakınına gelince çakar
			StrikeInterval = 1.8,
			Chains = 5,
			ChainRange = 12,
			ChainDamageMultiplier = 0.92,
			WanderRadius = 25,
			CloudSpeed = 22,
		},
		{
			Damage = 15,
			Cooldown = 0.1, -- bulut güncelleme aralığı; asıl saldırı hızı StrikeInterval
			Projectiles = 4, -- bulut sayısı
			Range = 9, -- bulut hedefin bu kadar yakınına gelince çakar
			StrikeInterval = 1.9,
			Chains = 5,
			ChainRange = 12,
			ChainDamageMultiplier = 0.92,
			WanderRadius = 25,
			CloudSpeed = 22,
		},
		{
			Damage = 16,
			Cooldown = 0.1, -- bulut güncelleme aralığı; asıl saldırı hızı StrikeInterval
			Projectiles = 5, -- bulut sayısı
			Range = 9, -- bulut hedefin bu kadar yakınına gelince çakar
			StrikeInterval = 2.0,
			Chains = 5,
			ChainRange = 12,
			ChainDamageMultiplier = 0.92,
			WanderRadius = 25,
			CloudSpeed = 22,
		},
		{
			Damage = 16,
			Cooldown = 0.1, -- bulut güncelleme aralığı; asıl saldırı hızı StrikeInterval
			Projectiles = 6, -- bulut sayısı
			Range = 9, -- bulut hedefin bu kadar yakınına gelince çakar
			StrikeInterval = 2.2,
			Chains = 5,
			ChainRange = 12,
			ChainDamageMultiplier = 0.92,
			WanderRadius = 25,
			CloudSpeed = 22,
		},
	},
}

return config
