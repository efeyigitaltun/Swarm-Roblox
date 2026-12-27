--!strict
-- F4-4 Ice Walker (Uncommon): oyuncu yürürken arkasında buz izi bırakır. Cooldown sn'de bir
-- basılan yere Area yarıçaplı bir buz parçası düşer, Duration sn kalır. Parçanın üstündeki mob
-- HitInterval sn'de bir Damage alır ve SlowDuration sn Slow oranında yavaşlar (bosslar ve Giant Demon yavaşlamaz).
-- Oyuncu yerinde durursa altındaki parça durduğu sürece kalır. Evrimi: weapon_ice_age.
-- Denge (sabit 120 mob, oyuncu daire çizerek yürürken, Sv1-5): ~106/145/175/219/273. Uncommon hedefinin (~130) üstünde:
-- Ekin izi iki kat genişletti (Area 2.5/3 -> 5/6) ve hasarı ~%10 artırdı.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_ice_walker",
	DisplayNameKey = "Weapon.IceWalker.Name",
	DescriptionKey = "Weapon.IceWalker.Desc",
	ModelName = "IceWalker",
	IconAssetId = "rbxassetid://0",
	Rarity = "Uncommon", -- kart çerçevesinin rengi (Common, Uncommon, Rare, Epic)
	IsStarter = false,
	MaxLevel = 6,
	-- Projectiles ve Range bu silahta kullanılmaz; Cooldown = iki buz parçası arası.
	Levels = {
		{
			Damage = 4.1,
			Cooldown = 0.3,
			Projectiles = 1,
			Range = 0,
			Area = 5,
			Duration = 2,
			HitInterval = 0.5,
			Slow = 0.4,
			SlowDuration = 1,
		},
		{
			Damage = 5.6,
			Cooldown = 0.3,
			Projectiles = 1,
			Range = 0,
			Area = 5,
			Duration = 2,
			HitInterval = 0.5,
			Slow = 0.4,
			SlowDuration = 1,
		},
		{
			Damage = 5.6,
			Cooldown = 0.3,
			Projectiles = 1,
			Range = 0,
			Area = 5,
			Duration = 2.5,
			HitInterval = 0.5,
			Slow = 0.4,
			SlowDuration = 1,
		},
		{
			Damage = 7,
			Cooldown = 0.3,
			Projectiles = 1,
			Range = 0,
			Area = 5,
			Duration = 2.5,
			HitInterval = 0.5,
			Slow = 0.4,
			SlowDuration = 1,
		},
		{
			Damage = 7.6,
			Cooldown = 0.3,
			Projectiles = 1,
			Range = 0,
			Area = 6,
			Duration = 2.5,
			HitInterval = 0.5,
			Slow = 0.5,
			SlowDuration = 1,
		},
		{
			Damage = 8.6,
			Cooldown = 0.3,
			Projectiles = 1,
			Range = 0,
			Area = 6,
			Duration = 2.5,
			HitInterval = 0.5,
			Slow = 0.5,
			SlowDuration = 1,
		},
	},
	EvolvesInto = "weapon_ice_age",
}

return config
