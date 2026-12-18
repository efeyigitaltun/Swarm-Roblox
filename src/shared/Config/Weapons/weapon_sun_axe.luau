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
	MaxLevel = 5,
	-- Projectiles bu silahta kullanılmaz.
	Levels = {
		{
			Damage = 36,
			Cooldown = 2.6,
			Projectiles = 1,
			Range = 12,
			Width = 3.5,
			BurnDamage = 3.6,
			Duration = 2,
			HitInterval = 0.5,
		},
		{
			Damage = 43.2,
			Cooldown = 2.5,
			Projectiles = 1,
			Range = 13,
			Width = 3.5,
			BurnDamage = 4.8,
			Duration = 2,
			HitInterval = 0.5,
		},
		{
			Damage = 52.8,
			Cooldown = 2.4,
			Projectiles = 1,
			Range = 14,
			Width = 3.5,
			BurnDamage = 6,
			Duration = 2,
			HitInterval = 0.5,
		},
		{
			Damage = 62.4,
			Cooldown = 2.25,
			Projectiles = 1,
			Range = 15,
			Width = 3.5,
			BurnDamage = 7.2,
			Duration = 2,
			HitInterval = 0.5,
		},
		{
			Damage = 74.4,
			Cooldown = 2.1,
			Projectiles = 1,
			Range = 16,
			Width = 3.5,
			BurnDamage = 9.6,
			Duration = 2,
			HitInterval = 0.5,
		},
	},
	EvolvesInto = "weapon_pride_axe",
}

return config
