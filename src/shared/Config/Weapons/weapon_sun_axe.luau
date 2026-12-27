--!strict
-- F2-4 Sun Axe (Rare): oyuncunun baktığı yöne düz bir ateş çizgisi atar. Çizgideki moblar anında Damage alır,
-- çizgi Duration sn yanan iz bırakır; iz HitInterval sn'de bir içindeki moblara BurnDamage verir.
-- Range = çizgi uzunluğu, Width = çizgi genişliği (Area statı ikisini de büyütür).
-- Denge hedefi: Sv5 sürü DPS ~160. Sv2 ve Sv4'ün bekleme/uzunluk değerleri ara değerdir.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_sun_axe",
	DisplayNameKey = "Weapon.SunAxe.Name",
	DescriptionKey = "Weapon.SunAxe.Desc",
	ModelName = "SunAxe",
	IconAssetId = "rbxassetid://0",
	Rarity = "Rare", -- kart çerçevesinin rengi (Common, Uncommon, Rare, Epic)
	IsStarter = false,
	MaxLevel = 6,
	-- Projectiles bu silahta kullanılmaz.
	Levels = {
		{
			Damage = 39.6,
			Cooldown = 2.6,
			Projectiles = 1,
			Range = 17, -- Ekin: x1.4 (12)
			Width = 5, -- Ekin: 3.5 -> 5
			BurnDamage = 4,
			Duration = 2,
			HitInterval = 0.5,
		},
		{
			Damage = 47.5,
			Cooldown = 2.5,
			Projectiles = 1,
			Range = 18, -- Ekin: x1.4 (13)
			Width = 5, -- Ekin: 3.5 -> 5
			BurnDamage = 5.3,
			Duration = 2,
			HitInterval = 0.5,
		},
		{
			Damage = 58.1,
			Cooldown = 2.4,
			Projectiles = 1,
			Range = 20, -- Ekin: x1.4 (14)
			Width = 5, -- Ekin: 3.5 -> 5
			BurnDamage = 6.6,
			Duration = 2,
			HitInterval = 0.5,
		},
		{
			Damage = 68.6,
			Cooldown = 2.25,
			Projectiles = 1,
			Range = 21, -- Ekin: x1.4 (15)
			Width = 5, -- Ekin: 3.5 -> 5
			BurnDamage = 7.9,
			Duration = 2,
			HitInterval = 0.5,
		},
		{
			Damage = 81.8,
			Cooldown = 2.1,
			Projectiles = 1,
			Range = 22, -- Ekin: x1.4 (16)
			Width = 5, -- Ekin: 3.5 -> 5
			BurnDamage = 10.6,
			Duration = 2,
			HitInterval = 0.5,
		},
		{
			Damage = 95,
			Cooldown = 2.0,
			Projectiles = 1,
			Range = 23,
			Width = 5,
			BurnDamage = 12.3,
			Duration = 2,
			HitInterval = 0.5,
		},
	},
	EvolvesInto = "weapon_pride_axe",
}

return config
