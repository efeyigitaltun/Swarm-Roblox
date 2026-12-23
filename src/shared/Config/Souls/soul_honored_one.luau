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
	Tiers = { {} },
	ShardCostPerTier = { 0 },
	Passive = { Range = 8, Slow = 0.4, Interval = 10 },
	Skill = {
		Cooldown = 15,
		Range = 12,
		SpreadRange = 25,
		Pull = 45,
		CastTime = 0.6,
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
