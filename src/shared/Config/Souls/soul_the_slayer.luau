--!strict
-- The Slayer (Legendary): run seviyesiyle güçlenir; delici ışınlar, meteor gibi düşen kızıl kara delik.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_the_slayer",
	DisplayNameKey = "Soul.TheSlayer.Name",
	DescriptionKey = "Soul.TheSlayer.Desc",
	ModelName = "TheSlayer",
	IconAssetId = "rbxassetid://128746903154729",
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
	Passive = { DamagePerLevel = 0.01, MaxDamageBonus = 0.25 },
	Skill = {
		IconAssetId = "rbxassetid://129034929059346",
		Cooldown = 12,
		Range = 45,
		Radius = 2.5,
		Targets = 3,
		Angle = 24,
		Damage = 80,
	},
	Ultimate = {
		IconAssetId = "rbxassetid://78217494452898",
		Cooldown = 75,
		Range = 40,
		CastTime = 0.8,
		Radius = 22,
		Damage = 240, -- patlama; 4 sn yanmayla toplam 440 (eski ultinin toplamı)
		Duration = 4,
		DamagePerSecond = 50,
	},
}

return config
