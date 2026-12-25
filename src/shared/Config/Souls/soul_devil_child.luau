--!strict
-- Devil Child (Rare): yerden çıkan ellerle düşmanları tutar.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_devil_child",
	DisplayNameKey = "Soul.DevilChild.Name",
	DescriptionKey = "Soul.DevilChild.Desc",
	ModelName = "DevilChild",
	IconAssetId = "rbxassetid://134064911340025",
	Rarity = "Rare",
	-- 1. seviye Soul'un kendi statı, sonraki her seviye üstüne eklenir (Ekin: sadece stat).
	Tiers = {
		{},
		{ CritDamage = 0.04, MaxHealth = 3 },
		{ CritDamage = 0.04, MaxHealth = 3 },
		{ CritDamage = 0.04, MaxHealth = 3 },
		{ CritDamage = 0.04, MaxHealth = 3 },
	},
	ShardCostPerTier = { 0, 4, 8, 14, 20 },
	Passive = { Interval = 6, Range = 25, Targets = 3, HoldTime = 1 },
	Skill = { IconAssetId = "rbxassetid://98442511279072", Cooldown = 16, Range = 18, FreezeTime = 1.5, Damage = 50 },
}

return config
