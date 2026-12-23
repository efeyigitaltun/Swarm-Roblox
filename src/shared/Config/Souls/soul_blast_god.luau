--!strict
-- Blast God (Rare): yürüdükçe sıradaki vuruşu patlar; Q havaya fırlayıp inerek patlatır.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_blast_god",
	DisplayNameKey = "Soul.BlastGod.Name",
	DescriptionKey = "Soul.BlastGod.Desc",
	ModelName = "BlastGod",
	IconAssetId = "rbxassetid://95627890865216",
	Rarity = "Rare",
	Tiers = { {} },
	ShardCostPerTier = { 0 },
	Passive = { WalkDistance = 40, Radius = 6, Damage = 20 },
	Skill = { Cooldown = 20, CastTime = 0.6, Range = 20, Damage = 70, Push = 8 },
}

return config
