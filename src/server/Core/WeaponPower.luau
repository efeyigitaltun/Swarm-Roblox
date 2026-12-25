--!strict
-- Kalıcı silah yükseltmesinin hasar çarpanı, oyuncu başına. WeaponUpgradeService yazar; run motoru
-- (SwarmService) ve antrenman alanı (TrainingService) her vuruşta okur, bu yüzden sadece tablo okur.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local WeaponUpgrade = require(ReplicatedStorage.Shared.Progression.WeaponUpgrade)

local WeaponPower = {}

local multipliers: { [Player]: { [string]: number } } = {}

-- levels: profildeki WeaponLevels. Evrimler kök silahın seviyesini alır.
function WeaponPower.Set(player: Player, levels: { [string]: number })
	local list = {}
	for id in Config.Weapons do
		list[id] = 1 + WeaponUpgrade.Bonus(WeaponUpgrade.LevelOf(levels, id))
	end
	multipliers[player] = list
end

function WeaponPower.Clear(player: Player)
	multipliers[player] = nil
end

-- Hasar kaynağının çarpanı; silah değilse (Soul, yansıtma) 1.
function WeaponPower.Multiplier(player: Player, sourceId: string): number
	local list = multipliers[player]
	return list and list[sourceId] or 1
end

return WeaponPower
