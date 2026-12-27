--!strict
-- Spear of Heaven (Uncommon, Ekin): zincire bağlı mızrak ucu oyuncunun çevresinde sürekli döner (OrbitSpeed tur/sn;
-- saldırı hızı statı hızlandırır). Zincirin süpürdüğü, Range içindeki her düşmana tur başına bir vuruş. Cooldown sadece güncelleme aralığı,
-- Projectiles kullanılmaz. Evrimi: weapon_last_chance.
-- Denge (hesap: 31 stud yarıçapta 120 mob, bonussuz sürü DPS): Sv1 ~33, Sv5 ~150 (Sand Tornado ~25 / ~105).
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.WeaponConfig = {
	Id = "weapon_spear_of_heaven",
	DisplayNameKey = "Weapon.SpearOfHeaven.Name",
	DescriptionKey = "Weapon.SpearOfHeaven.Desc",
	ModelName = "SpearOfHeaven",
	IconAssetId = "rbxassetid://0",
	Rarity = "Uncommon",
	IsStarter = false,
	MaxLevel = 6,
	Levels = {
		{ Damage = 9, Cooldown = 0.1, Projectiles = 1, Range = 7.2, OrbitSpeed = 1 },
		{ Damage = 12, Cooldown = 0.1, Projectiles = 1, Range = 7.4, OrbitSpeed = 1.05 },
		{ Damage = 14, Cooldown = 0.1, Projectiles = 1, Range = 7.7, OrbitSpeed = 1.1 },
		{ Damage = 16, Cooldown = 0.1, Projectiles = 1, Range = 8, OrbitSpeed = 1.2 },
		{ Damage = 17.5, Cooldown = 0.1, Projectiles = 1, Range = 8.5, OrbitSpeed = 1.3 },
		{ Damage = 19.5, Cooldown = 0.1, Projectiles = 1, Range = 8.8, OrbitSpeed = 1.4 },
	},
	EvolvesInto = "weapon_last_chance",
}

return config
