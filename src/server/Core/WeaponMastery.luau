--!strict
-- Silahların kalıcı seviyesinden (profil Weapons, Progression/WeaponLevel) gelen hasar çarpanı. EquipmentService
-- profil yüklenince ve silah seviye atlayınca yazar; SwarmService ve TrainingService her vuruşta okur. Evrim,
-- temel silahın çarpanını alır.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local WeaponLevel = require(ReplicatedStorage.Shared.Progression.WeaponLevel)

local WeaponMastery = {}

local factors: { [Player]: { [string]: number } } = setmetatable({}, { __mode = "k" }) :: any

function WeaponMastery.Set(player: Player, weapons: { [string]: Types.WeaponProgress })
	local map: { [string]: number } = {}
	for id, progress in weapons do
		local config = Config.Weapons[id]
		if config == nil then
			continue -- kaldırılmış silah
		end
		local factor = 1 + WeaponLevel.Bonus(progress.Level)
		map[id] = factor
		if config.EvolvesInto then
			map[config.EvolvesInto] = factor
		end
	end
	factors[player] = map
end

-- Bu kaynağın (silah ID'si) hasar çarpanı; silah değilse ya da seviyesi yoksa 1.
function WeaponMastery.Factor(player: Player, sourceId: string): number
	local map = factors[player]
	return map and map[sourceId] or 1
end

return WeaponMastery
