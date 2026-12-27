--!strict
-- F2-5 evrimi Tsunami: weapon_aqua_splash 6. seviyede buna dönüşür. 3 sn'de bir en yakın düşmana doğru ekran
-- genişliğinde tek dev dalga; değdiği her mobu vurur ve uzağa iter (bosslar ve Giant Demon itilmez).
-- Denge hedefi (120 mobluk test alanı): Uncommon evo ~290; Ekin hasarı artırdı (18.9 -> 36 -> 50), bossta da Aqua Splash Sv6'in altında kalmaz.
-- Evrim tek seviyedir: evrimden sonra seviye almaz, kart havuzundan çıkar (IsEvolution = true, MaxLevel = 1).
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_tsunami",
	DisplayNameKey = "Weapon.Tsunami.Name",
	DescriptionKey = "Weapon.Tsunami.Desc",
	ModelName = "Tsunami",
	IconAssetId = "rbxassetid://0",
	Rarity = "Uncommon", -- kart çerçevesinin rengi (Common, Uncommon, Rare, Epic)
	IsStarter = false,
	IsEvolution = true,
	MaxLevel = 1,
	Levels = {
		{ Damage = 50, Cooldown = 3, Projectiles = 1, Range = 35, Width = 40, Knockback = 15, ProjectileSpeed = 30 },
	},
}

return config
