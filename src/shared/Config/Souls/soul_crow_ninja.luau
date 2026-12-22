--!strict
-- Crow Ninja (Epic). Pasifi, Q yeteneği ve ultisi henüz belirlenmedi (Ekin yazacak); statlar yer tutucu.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_crow_ninja",
	DisplayNameKey = "Soul.CrowNinja.Name",
	DescriptionKey = "Soul.CrowNinja.Desc",
	ModelName = "CrowNinja",
	IconAssetId = "rbxassetid://0",
	Rarity = "Epic",
	Tiers = {
		{ MoveSpeed = 0.05 },
		{ MoveSpeed = 0.03, AttackSpeed = 0.05 },
		{ CritChance = 0.05 },
	},
	ShardCostPerTier = { 0, 15, 40 },
}

return config
