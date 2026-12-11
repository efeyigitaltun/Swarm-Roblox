--!strict
-- ÖRNEK Soul: özgün karakter (karga maskeli ninja). Hız odaklı, aktif yeteneği etrafına tüy fırtınası.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_crow_ninja",
	DisplayNameKey = "Soul.CrowNinja.Name",
	DescriptionKey = "Soul.CrowNinja.Desc",
	ModelName = "CrowNinja",
	IconAssetId = "rbxassetid://0",
	Rarity = "Legendary",
	Tiers = {
		{ MoveSpeed = 0.05 },
		{ MoveSpeed = 0.03, AttackSpeed = 0.05 },
		{ CritChance = 0.05 },
	},
	ShardCostPerTier = { 0, 15, 40 },
	Ability = { Cooldown = 12, Damage = 30, Range = 15, DamagePerTier = 0.1 },
}

return config
