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
	-- Mavi: BlueRange ilerideki noktaya SpreadRange içindekileri Duration boyunca çeker (boss çekilmez). Bu sürede ikinci
	-- basış Kırmızı: Mavi'nin noktasına uçar, Radius alanda patlar. Bekleme ilk basıştan sayılır.
	-- Ekin: iki alan aynı, Mavi'nin topladığı herkesi Kırmızı vurur.
	Skill = {
		IconAssetId = "rbxassetid://90479734515554",
		Cooldown = 15,
		BlueRange = 30,
		Duration = 3,
		SpreadRange = 25,
		Pull = 45,
		ProjectileSpeed = 90,
		Radius = 25,
		Damage = 140,
		Push = 10,
	},
	Ultimate = {
		IconAssetId = "rbxassetid://96994993535390",
		Cooldown = 85,
		Range = 340, -- bütün harita (Ekin); mob alanının köşeden köşeye uzunluğu ~333
		-- Donma süresi. Sahne ve donma boyunca yeni mob doğmaz (Ekin).
		Duration = 6,
		Weaken = 0.5,
		BossWeaken = 0.5,
		BossFreezeTime = 2,
		SceneTime = 1.5,
		SceneColor = Color3.fromRGB(130, 190, 255),
	},
}

return config
