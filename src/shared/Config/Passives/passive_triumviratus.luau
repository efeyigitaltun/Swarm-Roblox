--!strict
-- F2-6 Kombo pasif kart (Ekin): saldırı hızı, hasar ve krit hasarını birlikte artırır (tekli kartların yaklaşık yarısı).
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.PassiveCardConfig = {
	Id = "passive_triumviratus",
	DisplayNameKey = "Passive.Triumviratus.Name",
	DescriptionKey = "Passive.Triumviratus.Desc",
	IconAssetId = "rbxassetid://0",
	StatPerLevel = { AttackSpeed = 0.03, Damage = 0.04, CritDamage = 0.08 },
}

return config
