--!strict
-- Vengeful Shinobi (Legendary): vurulunca elektrik yayar; bosslara güçlü, hasar almadan atılma; yolundakileri delen dev ok.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_vengeful_shinobi",
	DisplayNameKey = "Soul.VengefulShinobi.Name",
	DescriptionKey = "Soul.VengefulShinobi.Desc",
	ModelName = "VengefulShinobi",
	IconAssetId = "rbxassetid://120254242432272",
	Rarity = "Legendary",
	-- 1. seviye Soul'un kendi statı, sonraki her seviye üstüne eklenir (Ekin: sadece stat).
	Tiers = {
		{},
		{ CritChance = 0.012, MaxHealth = 5 },
		{ CritChance = 0.012, MaxHealth = 5 },
		{ CritChance = 0.012, MaxHealth = 5 },
		{ CritChance = 0.012, MaxHealth = 5 },
	},
	ShardCostPerTier = { 0, 15, 15, 30, 45 },
	Passive = { Interval = 6, Range = 8, Damage = 30, FreezeTime = 1 },
	-- BossDamage: atılmanın da patlamanın da bossa fazlası
	Skill = {
		IconAssetId = "rbxassetid://82154887243711",
		Cooldown = 13,
		Range = 28,
		Radius = 4,
		Damage = 110,
		BossDamage = 0.5,
		Protection = 1,
		BlastRadius = 6,
		BlastDamage = 40,
	},
	-- Ok: Range bütün haritayı aşar (Ekin: mesafe sınırı yok; köşeden köşeye ~333 stud), Width = genişliği (boyu 16 stud, sadece görsel: ProjectileRenderer GiantArrow)
	Ultimate = {
		IconAssetId = "rbxassetid://109567719923715",
		Cooldown = 75,
		Range = 340,
		Width = 6,
		ProjectileSpeed = 80,
		Damage = 450,
		Slow = 0.4,
		SlowDuration = 3,
	},
}

return config
