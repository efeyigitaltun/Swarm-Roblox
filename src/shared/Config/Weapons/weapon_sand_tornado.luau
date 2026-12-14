--!strict
-- F2-4 Sand Tornado (Uncommon): Cooldown sn'de bir Projectiles kadar hortum çıkar; hortumlar Duration sn boyunca
-- oyuncunun çevresinde OrbitRadius yarıçapında döner. Hortumun Area alanındaki mob HitInterval sn'de bir
-- Damage alır ve SlowDuration sn Slow oranında yavaşlar (bosslar ve Giant Demon yavaşlamaz).
-- Bir mob birden çok hortuma değse de HitInterval'da bir vurulur.
-- Denge hedefi: Sv5 sürü DPS ~130. Sv3 hasarı ara değerdir.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_sand_tornado",
	DisplayNameKey = "Weapon.SandTornado.Name",
	DescriptionKey = "Weapon.SandTornado.Desc",
	ModelName = "SandTornado",
	IconAssetId = "rbxassetid://0",
	IsStarter = false,
	MaxLevel = 5,
	-- Range bu silahta kullanılmaz.
	Levels = {
		{
			Damage = 5,
			Cooldown = 4,
			Projectiles = 1,
			Range = 0,
			Area = 5,
			Duration = 3,
			HitInterval = 0.5,
			Slow = 0.4,
			SlowDuration = 1,
			OrbitRadius = 7,
			OrbitSpeed = 0.5,
		},
		{
			Damage = 6,
			Cooldown = 4,
			Projectiles = 1,
			Range = 0,
			Area = 5,
			Duration = 3.5,
			HitInterval = 0.5,
			Slow = 0.4,
			SlowDuration = 1,
			OrbitRadius = 7,
			OrbitSpeed = 0.5,
		},
		{
			Damage = 7,
			Cooldown = 4,
			Projectiles = 2,
			Range = 0,
			Area = 5,
			Duration = 3.5,
			HitInterval = 0.5,
			Slow = 0.4,
			SlowDuration = 1,
			OrbitRadius = 7,
			OrbitSpeed = 0.5,
		},
		{
			Damage = 8,
			Cooldown = 4,
			Projectiles = 2,
			Range = 0,
			Area = 6,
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
			Area = 7,
			Duration = 4,
			HitInterval = 0.5,
			Slow = 0.5,
			SlowDuration = 1,
			OrbitRadius = 7,
			OrbitSpeed = 0.5,
		},
	},
}

return config
