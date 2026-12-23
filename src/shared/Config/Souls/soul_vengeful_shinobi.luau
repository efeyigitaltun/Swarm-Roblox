--!strict
-- Vengeful Shinobi (Legendary): vurulunca elektrik yayar; bosslara güçlü atılma, dev ok.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.SoulConfig = {
	Id = "soul_vengeful_shinobi",
	DisplayNameKey = "Soul.VengefulShinobi.Name",
	DescriptionKey = "Soul.VengefulShinobi.Desc",
	ModelName = "VengefulShinobi",
	IconAssetId = "rbxassetid://120254242432272",
	Rarity = "Legendary",
	Tiers = { {} },
	ShardCostPerTier = { 0 },
	Passive = { Interval = 6, Range = 8, Damage = 30, FreezeTime = 1 },
	Skill = { Cooldown = 13, Range = 28, Radius = 4, Damage = 110, BossDamage = 0.5 },
	Ultimate = { Cooldown = 75, Range = 45, Radius = 28, Damage = 450 },
}

return config
