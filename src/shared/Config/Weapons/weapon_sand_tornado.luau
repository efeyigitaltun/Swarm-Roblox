--!strict
-- F2-4 Sand Tornado (Uncommon): Cooldown sn'de bir Projectiles kadar hortum çıkar; hortumlar Duration sn boyunca
-- oyuncunun çevresinde OrbitRadius yarıçapında döner. Hortumun Area alanındaki mob HitInterval sn'de bir
-- Damage alır ve SlowDuration sn Slow oranında yavaşlar (bosslar ve Giant Demon yavaşlamaz).
-- Bir mob birden çok hortuma değse de HitInterval'da bir vurulur.
-- Denge (tahmini sürü DPS Sv1-5): ~48/64/108/128/193. Ekin: hasar ~+%30-40.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_sand_tornado",
	DisplayNameKey = "Weapon.SandTornado.Name",
	DescriptionKey = "Weapon.SandTornado.Desc",
	ModelName = "SandTornado",
	IconAssetId = "rbxassetid://0",
	Rarity = "Uncommon", -- kart çerçevesinin rengi (Common, Uncommon, Rare, Epic)
	IsStarter = false,
	MaxLevel = 5,
	-- Range bu silahta kullanılmaz.
	Levels = {
		{
			Damage = 8.5,
			Cooldown = 4,
			Projectiles = 1,
			Range = 0,
			Area = 3,
			Duration = 3,
			HitInterval = 0.5,
			Slow = 0.4,
			SlowDuration = 1,
			OrbitRadius = 7,
			OrbitSpeed = 0.5,
		},
		{
			Damage = 10,
			Cooldown = 4,
			Projectiles = 1,
			Range = 0,
			Area = 3,
			Duration = 3.5,
			HitInterval = 0.5,
			Slow = 0.4,
			SlowDuration = 1,
			OrbitRadius = 7,
			OrbitSpeed = 0.5,
		},
		{
			Damage = 8.5,
			Cooldown = 4,
			Projectiles = 2,
			Range = 0,
			Area = 3,
			Duration = 3.5,
			HitInterval = 0.5,
			Slow = 0.4,
			SlowDuration = 1,
			OrbitRadius = 7,
			OrbitSpeed = 0.5,
		},
		{
			Damage = 10,
			Cooldown = 4,
			Projectiles = 2,
			Range = 0,
			Area = 3,
			Duration = 3.5,
			HitInterval = 0.5,
			Slow = 0.4,
			SlowDuration = 1,
			OrbitRadius = 7,
			OrbitSpeed = 0.5,
		},
		{
			Damage = 9,
			Cooldown = 4,
			Projectiles = 3,
			Range = 0,
			Area = 3.2,
			Duration = 4,
			HitInterval = 0.5,
			Slow = 0.5,
			SlowDuration = 1,
			OrbitRadius = 7,
			OrbitSpeed = 0.5,
		},
	},
	EvolvesInto = "weapon_desert_storm",
}

return config
