--!strict
-- Pirate Hunter (Epic): üç kılıç: güçlü kritikler, keserek atılma, düşmanları çeken kılıç hortumu.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_pirate_hunter",
	DisplayNameKey = "Soul.PirateHunter.Name",
	DescriptionKey = "Soul.PirateHunter.Desc",
	ModelName = "PirateHunter",
	IconAssetId = "rbxassetid://75878879537949",
	Rarity = "Epic",
	-- 1. seviye Soul'un kendi statı, sonraki her seviye üstüne eklenir (Ekin: sadece stat).
	Tiers = {
		{ CritChance = 0.08 },
		{ CritDamage = 0.05, MaxHealth = 4 },
		{ CritDamage = 0.05, MaxHealth = 4 },
		{ CritDamage = 0.05, MaxHealth = 4 },
		{ CritDamage = 0.05, MaxHealth = 4 },
	},
	ShardCostPerTier = { 0, 5, 10, 20, 30 },
	Passive = { CritBonus = 0.2 },
	Skill = {
		IconAssetId = "rbxassetid://112078440140374",
		Cooldown = 14,
		CastTime = 0.45, -- atılmadan önce kılıçlar kalkık durur, aurası büyür
		Range = 55,
		Radius = 4,
		Damage = 90,
		FreezeTime = 0.5, -- atılma bitince bu kadar sonra kesilirler
		HoldTime = 0.2,
		Protection = 0.5,
	},
	Ultimate = {
		IconAssetId = "rbxassetid://140139339792679",
		Cooldown = 60,
		Range = 12,
		Radius = 30,
		Duration = 4,
		DamagePerSecond = 80,
		Pull = 16,
	},
}

return config
