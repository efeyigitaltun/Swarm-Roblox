--!strict
-- Lava Staff (Rare, Ekin): alan hasarı. Cooldown sn'de bir Range içindeki rastgele Projectiles + ProjectileCount
-- düşmanın konumuna lav topu fırlatır. Top oraya varınca Area yarıçapında patlar (Damage) ve Duration sn yanan
-- bir lav birikintisi bırakır: birikinti HitInterval sn'de bir içindeki moblara BurnDamage verir.
-- Area statı patlamayı ve birikintiyi büyütür. Evrimi sonra belirlenecek.
-- Denge (Ekin onayı): ilk değerler Sv5'te Sun Axe'ın ~5 katıydı; hedef Sv1 ~270, Sv5 ~1400 (120 mob, 15 sn).
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_lava_staff",
	DisplayNameKey = "Weapon.LavaStaff.Name",
	DescriptionKey = "Weapon.LavaStaff.Desc",
	ModelName = "LavaStaff",
	IconAssetId = "rbxassetid://0",
	Rarity = "Rare", -- kart çerçevesinin rengi (Common, Uncommon, Rare, Epic)
	IsStarter = false,
	MaxLevel = 6,
	-- Duration = birikintinin ömrü (sn), HitInterval = birikinti tik aralığı (sn).
	Levels = {
		{
			Damage = 12.1,
			Cooldown = 1.6,
			Projectiles = 1,
			Range = 30,
			Area = 4.5,
			ProjectileSpeed = 45,
			BurnDamage = 1.7,
			HitInterval = 0.5,
			Duration = 1.5,
		},
		{
			Damage = 13.2,
			Cooldown = 1.55,
			Projectiles = 1,
			Range = 30,
			Area = 4.5,
			ProjectileSpeed = 45,
			BurnDamage = 1.7,
			HitInterval = 0.5,
			Duration = 1.5,
		},
		{
			Damage = 14.3,
			Cooldown = 1.5,
			Projectiles = 2,
			Range = 30,
			Area = 4.75,
			ProjectileSpeed = 45,
			BurnDamage = 1.9,
			HitInterval = 0.5,
			Duration = 1.5,
		},
		{
			Damage = 16,
			Cooldown = 1.4,
			Projectiles = 2,
			Range = 30,
			Area = 4.75,
			ProjectileSpeed = 45,
			BurnDamage = 2.2,
			HitInterval = 0.5,
			Duration = 1.5,
		},
		{
			Damage = 17.6,
			Cooldown = 1.3,
			Projectiles = 3,
			Range = 30,
			Area = 5,
			ProjectileSpeed = 45,
			BurnDamage = 2.2,
			HitInterval = 0.5,
			Duration = 1.5,
		},
		{
			Damage = 19.5,
			Cooldown = 1.25,
			Projectiles = 3,
			Range = 30,
			Area = 5,
			ProjectileSpeed = 45,
			BurnDamage = 2.4,
			HitInterval = 0.5,
			Duration = 1.5,
		},
	},
	EvolvesInto = "weapon_eruption",
}

return config
