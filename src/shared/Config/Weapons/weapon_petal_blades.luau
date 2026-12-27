--!strict
-- F2-4 Petal Blades (Epic): Projectiles kadar yaprak bıçak oyuncunun çevresinde sürekli döner (OrbitRadius
-- yarıçap, OrbitSpeed tur/sn). Yaprağın Area alanına giren mob Damage alır; aynı mob HitInterval sn'de bir vurulur.
-- Cooldown sadece güncelleme aralığıdır; saldırı hızı statı dönüşü hızlandırır.
-- Denge hedefi: Sv5 sürü DPS ~200 (Area 2 ile ölçüldü: 200).
-- Ekin: Petal Blades ve Blossom Ring hasarı +%15.
-- Ekin: dönme hızı 2 katı; aynı mob 0.5 yerine 0.4 sn'de bir vurulur; hasar +%10 (itme yüzünden 0.4 aralığı tek başına sadece +%2-3 verdi).
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_petal_blades",
	DisplayNameKey = "Weapon.PetalBlades.Name",
	DescriptionKey = "Weapon.PetalBlades.Desc",
	ModelName = "PetalBlades",
	IconAssetId = "rbxassetid://0",
	Rarity = "Epic", -- kart çerçevesinin rengi (Common, Uncommon, Rare, Epic)
	IsStarter = false,
	MaxLevel = 6,
	-- Range bu silahta kullanılmaz.
	Levels = {
		{
			Damage = 8.6, -- Ekin: +%10 (7.8)
			Cooldown = 0.1,
			Projectiles = 3,
			Range = 0,
			Area = 2,
			HitInterval = 0.4, -- Ekin: 0.5 -> 0.4
			Knockback = 1, -- Ekin: çok az itme
			OrbitRadius = 6,
			OrbitSpeed = 1.2, -- Ekin: dönme hızı x2 (0.6)
		},
		{
			Damage = 9.8, -- Ekin: +%10 (8.9)
			Cooldown = 0.1,
			Projectiles = 4,
			Range = 0,
			Area = 2,
			HitInterval = 0.4, -- Ekin: 0.5 -> 0.4
			Knockback = 1, -- Ekin: çok az itme
			OrbitRadius = 6,
			OrbitSpeed = 1.2, -- Ekin: dönme hızı x2 (0.6)
		},
		{
			Damage = 13.3, -- Ekin: +%10 (12.1)
			Cooldown = 0.1,
			Projectiles = 5,
			Range = 0,
			Area = 2,
			HitInterval = 0.4, -- Ekin: 0.5 -> 0.4
			Knockback = 1, -- Ekin: çok az itme
			OrbitRadius = 6.5,
			OrbitSpeed = 1.2, -- Ekin: dönme hızı x2 (0.6)
		},
		{
			Damage = 14.6, -- Ekin: +%10 (13.3)
			Cooldown = 0.1,
			Projectiles = 6,
			Range = 0,
			Area = 2,
			HitInterval = 0.4, -- Ekin: 0.5 -> 0.4
			Knockback = 1, -- Ekin: çok az itme
			OrbitRadius = 6.5,
			OrbitSpeed = 1.6, -- Ekin: dönme hızı x2 (0.8)
		},
		{
			Damage = 18.3, -- Ekin: +%10 (16.6)
			Cooldown = 0.1,
			Projectiles = 7,
			Range = 0,
			Area = 2,
			HitInterval = 0.4, -- Ekin: 0.5 -> 0.4
			Knockback = 1, -- Ekin: çok az itme
			OrbitRadius = 7.5,
			OrbitSpeed = 1.6, -- Ekin: dönme hızı x2 (0.8)
		},
		{
			Damage = 21,
			Cooldown = 0.1,
			Projectiles = 7,
			Range = 0,
			Area = 2,
			HitInterval = 0.4,
			Knockback = 1,
			OrbitRadius = 7.5,
			OrbitSpeed = 1.6,
		},
	},
	EvolvesInto = "weapon_blossom_ring",
}

return config
