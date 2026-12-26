--!strict
-- F2-6 Kombo pasif kart (Ekin): saldırı hızı, hasar ve krit hasarını birlikte artırır; karşılığında hareket hızı ve
-- max canı düşürür. Nerfler nadirlikle büyümez (ProgressionService); kart en fazla 10 kez alınır.
local Types = require(script.Parent.Parent.Parent.Types)

local config: Types.PassiveCardConfig = {
	Id = "passive_triumviratus",
	DisplayNameKey = "Passive.Triumviratus.Name",
	DescriptionKey = "Passive.Triumviratus.Desc",
	IconAssetId = "rbxassetid://0",
	MaxLevel = 10,
	StatPerLevel = { AttackSpeed = 0.04, Damage = 0.05, CritDamage = 0.1, MoveSpeed = -0.03, MaxHealth = -10 },
}

return config
