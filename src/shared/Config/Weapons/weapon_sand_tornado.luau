--!strict
-- F2-4 Sand Tornado (Uncommon): Cooldown sn'de bir Projectiles kadar hortum oyuncudan çıkar, hafif zikzakla
-- uzaklaşır (Ekin: oyuncunun etrafında dönmez) ve Duration sn sonra biter. PullRadius içindeki mobları kendine
-- çeker; Area alanındaki mob HitInterval sn'de bir Damage alır ve SlowDuration sn Slow oranında yavaşlar
-- (bosslar ve Giant Demon çekilmez, yavaşlamaz). Bir mob birden çok hortuma değse de HitInterval'da bir vurulur.
-- Denge (yürüyen oyuncu, 120 mob, tahmini sürü DPS Sv1-5): ~43/53/81/94/131.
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
			Damage = 9,
			Cooldown = 4,
			Projectiles = 1,
			Range = 0,
			Area = 3.5,
			Duration = 3,
			HitInterval = 0.5,
			Slow = 0.4,
			SlowDuration = 1,
			ProjectileSpeed = 10,
			ZigzagWidth = 3,
			ZigzagTime = 1.4,
			PullRadius = 7,
			PullSpeed = 5,
		},
		{
			Damage = 10.5,
			Cooldown = 4,
			Projectiles = 1,
			Range = 0,
			Area = 3.5,
			Duration = 3.5,
			HitInterval = 0.5,
			Slow = 0.4,
			SlowDuration = 1,
			ProjectileSpeed = 10,
			ZigzagWidth = 3,
			ZigzagTime = 1.4,
			PullRadius = 7,
			PullSpeed = 5,
		},
		{
			Damage = 9,
			Cooldown = 4,
			Projectiles = 2,
			Range = 0,
			Area = 3.5,
			Duration = 3.5,
			HitInterval = 0.5,
			Slow = 0.4,
			SlowDuration = 1,
			ProjectileSpeed = 10,
			ZigzagWidth = 3,
			ZigzagTime = 1.4,
			PullRadius = 7,
			PullSpeed = 5,
		},
		{
			Damage = 10.5,
			Cooldown = 4,
			Projectiles = 2,
			Range = 0,
			Area = 3.5,
			Duration = 3.5,
			HitInterval = 0.5,
			Slow = 0.4,
			SlowDuration = 1,
			ProjectileSpeed = 10,
			ZigzagWidth = 3,
			ZigzagTime = 1.4,
			PullRadius = 7,
			PullSpeed = 5,
		},
		{
			Damage = 9.5,
			Cooldown = 4,
			Projectiles = 3,
			Range = 0,
			Area = 4,
			Duration = 4,
			HitInterval = 0.5,
			Slow = 0.5,
			SlowDuration = 1,
			ProjectileSpeed = 10,
			ZigzagWidth = 3,
			ZigzagTime = 1.4,
			PullRadius = 7,
			PullSpeed = 5,
		},
	},
	EvolvesInto = "weapon_desert_storm",
}

return config
