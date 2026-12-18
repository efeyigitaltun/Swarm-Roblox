--!strict
-- Lava Staff (Rare, Ekin): alan hasarı. Cooldown sn'de bir Range içindeki rastgele Projectiles + ProjectileCount
-- düşmanın konumuna lav topu fırlatır. Top oraya varınca Area yarıçapında patlar (Damage) ve Duration sn yanan
-- bir lav birikintisi bırakır: birikinti HitInterval sn'de bir içindeki moblara BurnDamage verir.
-- Area statı patlamayı ve birikintiyi büyütür. Evrimi sonra belirlenecek.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_lava_staff",
	DisplayNameKey = "Weapon.LavaStaff.Name",
	DescriptionKey = "Weapon.LavaStaff.Desc",
	ModelName = "LavaStaff",
	IconAssetId = "rbxassetid://0",
	Rarity = "Rare", -- kart çerçevesinin rengi (Common, Uncommon, Rare, Epic)
	IsStarter = false,
	MaxLevel = 5,
	-- Duration = birikintinin ömrü (sn), HitInterval = birikinti tik aralığı (sn).
	Levels = {
		{
			Damage = 14,
			Cooldown = 1.6,
			Projectiles = 1,
			Range = 30,
			Area = 5,
			ProjectileSpeed = 45,
			BurnDamage = 3,
			HitInterval = 0.5,
			Duration = 2,
		},
		{
			Damage = 17,
			Cooldown = 1.55,
			Projectiles = 1,
			Range = 30,
			Area = 5.25,
			ProjectileSpeed = 45,
			BurnDamage = 3.5,
			HitInterval = 0.5,
			Duration = 2,
		},
		{
			Damage = 19,
			Cooldown = 1.5,
			Projectiles = 2,
			Range = 30,
			Area = 5.5,
			ProjectileSpeed = 45,
			BurnDamage = 4,
			HitInterval = 0.5,
			Duration = 2,
		},
		{
			Damage = 21,
			Cooldown = 1.4,
			Projectiles = 2,
			Range = 30,
			Area = 6,
			ProjectileSpeed = 45,
			BurnDamage = 4.5,
			HitInterval = 0.5,
			Duration = 2,
		},
		{
			Damage = 24,
			Cooldown = 1.3,
			Projectiles = 3,
			Range = 30,
			Area = 6.5,
			ProjectileSpeed = 45,
			BurnDamage = 5,
			HitInterval = 0.5,
			Duration = 2,
		},
	},
	EvolvesInto = nil,
}

return config
