--!strict
-- Pan Hime (Mythic, destek): takımı iyileştirir, kalkanlar ve run'da bir kez takım arkadaşı diriltir (Ekin).
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_pan_hime",
	DisplayNameKey = "Soul.PanHime.Name",
	DescriptionKey = "Soul.PanHime.Desc",
	ModelName = "PanHime",
	IconAssetId = "rbxassetid://73086349922819",
	Rarity = "Mythic",
	-- 1. seviye Soul'un kendi statı, sonraki her seviye üstüne eklenir (Ekin: sadece stat).
	Tiers = {
		{},
		{ DamageReduction = 0.015, MaxHealth = 6 },
		{ DamageReduction = 0.015, MaxHealth = 6 },
		{ DamageReduction = 0.015, MaxHealth = 6 },
		{ DamageReduction = 0.015, MaxHealth = 6 },
	},
	ShardCostPerTier = { 0, 40, 40, 40, 40 },
	-- SoloHealPerSecond: ayakta takım arkadaşı yokken (Ekin)
	Passive = { HealPerSecond = 0.75, SoloHealPerSecond = 1, Range = 60 },
	Skill = { IconAssetId = "rbxassetid://131599241685477", Cooldown = 18, Shield = 30, Duration = 5 }, -- Range yok: bütün takım
	Ultimate = {
		IconAssetId = "rbxassetid://87597524568068",
		Cooldown = 0,
		OncePerRun = true,
		SelfRevive = true,
		ReviveHealth = 0.5,
		ReviveProtection = 3,
		SceneTime = 1.5,
		SceneColor = Color3.fromRGB(255, 190, 90),
	},
}

return config
