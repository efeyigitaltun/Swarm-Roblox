--!strict
-- Dattebayo (Legendary): canı azalınca yenilenir, gücünü takımla paylaşır, yolunu delip patlayan dev shuriken.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_dattebayo",
	DisplayNameKey = "Soul.Dattebayo.Name",
	DescriptionKey = "Soul.Dattebayo.Desc",
	ModelName = "Dattebayo",
	IconAssetId = "rbxassetid://81507961802134",
	Rarity = "Legendary",
	-- 1. seviye Soul'un kendi statı, sonraki her seviye üstüne eklenir (Ekin: sadece stat).
	Tiers = {
		{},
		{ Damage = 0.025, MaxHealth = 5 },
		{ Damage = 0.025, MaxHealth = 5 },
		{ Damage = 0.025, MaxHealth = 5 },
		{ Damage = 0.025, MaxHealth = 5 },
	},
	ShardCostPerTier = { 0, 15, 15, 30, 45 },
	Passive = { Threshold = 0.3, HealPerSecond = 6, HealDuration = 5, Interval = 60 },
	Skill = {
		IconAssetId = "rbxassetid://80513732583367",
		Cooldown = 14,
		Range = 40,
		Duration = 3,
		HealPerSecond = 6,
		DamageBonus = 0.2,
		AttackSpeed = 0.2,
	},
	-- Shuriken: Range = uçtuğu yol, Width = genişliği (yer tutucu boyu ProjectileRenderer'da), sonunda patlama.
	-- Uçarken SpreadRange içindekileri kendine çeker (Ekin: Mavi kadar güçlü değil; onunki 45). Yavaşlatma patlamada da geçerli.
	Ultimate = {
		IconAssetId = "rbxassetid://120497400467446",
		Cooldown = 75,
		Range = 80,
		Width = 10,
		ProjectileSpeed = 60,
		Damage = 120,
		BlastRadius = 22,
		BlastDamage = 300,
		SpreadRange = 18,
		Pull = 20,
		Slow = 0.4,
		SlowDuration = 3,
	},
}

return config
