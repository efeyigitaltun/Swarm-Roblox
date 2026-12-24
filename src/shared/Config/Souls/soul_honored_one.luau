--!strict
-- The Honored One (Mythic): ona ulaşılamaz; çeker, patlatır, sonsuz boşlukta dondurur.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_honored_one",
	DisplayNameKey = "Soul.HonoredOne.Name",
	DescriptionKey = "Soul.HonoredOne.Desc",
	ModelName = "HonoredOne",
	IconAssetId = "rbxassetid://132662924002904",
	Rarity = "Mythic",
	-- 1. seviye Soul'un kendi statı, sonraki her seviye üstüne eklenir (Ekin: sadece stat).
	Tiers = {
		{},
		{ Damage = 0.03, MaxHealth = 6 },
		{ Damage = 0.03, MaxHealth = 6 },
		{ Damage = 0.03, MaxHealth = 6 },
		{ Damage = 0.03, MaxHealth = 6 },
	},
	ShardCostPerTier = { 0, 40, 40, 40, 40 },
	Passive = { Range = 8, Slow = 0.4, Interval = 10 },
	-- Mavi: BlueRange ilerideki noktaya SpreadRange içindekileri Duration boyunca çeker. Bu sürede ikinci basış Kırmızı:
	-- Range kadar uçar, Radius alanda patlar. Bekleme ilk basıştan sayılır.
	Skill = {
		Cooldown = 15,
		BlueRange = 30,
		Duration = 3,
		SpreadRange = 25,
		Pull = 45,
		Range = 50,
		Width = 4,
		ProjectileSpeed = 90,
		Radius = 14,
		Damage = 140,
		Push = 10,
	},
	Ultimate = {
		Cooldown = 85,
		Range = 40,
		Duration = 5,
		Weaken = 0.5,
		BossWeaken = 0.5,
		BossFreezeTime = 1.5,
		SceneTime = 1.5,
		SceneColor = Color3.fromRGB(130, 190, 255),
	},
}

return config
