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
	Tiers = { {} }, -- Tier bonusları henüz belirlenmedi
	ShardCostPerTier = { 0 },
	-- SoloHealPerSecond: ayakta takım arkadaşı yokken (Ekin)
	Passive = { HealPerSecond = 0.75, SoloHealPerSecond = 1, Range = 60 },
	Skill = { Cooldown = 18, Shield = 30, Duration = 5 }, -- Range yok: bütün takım
	Ultimate = {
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
