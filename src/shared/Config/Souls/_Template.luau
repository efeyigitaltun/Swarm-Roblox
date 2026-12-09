--!strict
-- ŞABLON: yeni Soul için kopyalayın, adını Soul'un ID'si yapın (soul_xxx.luau).
-- Ability verirseniz src/server/Souls/<aynı id>.luau zorunludur. Sadece stat veren Soul'da Ability = nil.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_template",
	DisplayNameKey = "Soul.Template.Name",
	DescriptionKey = "Soul.Template.Desc",
	ModelName = "SoulTemplate",
	IconAssetId = "rbxassetid://0",
	Rarity = "Common",
	Tiers = {
		{ Damage = 0.05 },
		{ Damage = 0.05, MoveSpeed = 0.05 },
	},
	ShardCostPerTier = { 0, 10 },
	Ability = nil,
}

return config
