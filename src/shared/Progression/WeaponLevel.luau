--!strict
-- Silahların kalıcı seviyesi (Config/Equipment Weapons). Lobide altın ve aynı silahın kopyasıyla artar; run
-- içindeki kart seviyesinden ayrıdır. Saf modül: sunucu ve istemci aynı sonucu üretir. Evrimin kendi kaydı
-- yoktur, temel silahın seviyesini kullanır.
local Config = require(script.Parent.Parent.Config)
local Equipment = require(script.Parent.Equipment)
local Types = require(script.Parent.Parent.Types)

local WeaponLevel = {}

local SETTINGS = Config.Equipment
local NONE: Types.WeaponProgress = table.freeze({ Level = 1, Copies = 0 })

-- Kayıttaki ilerleme; yoksa Seviye 1, kopya 0 (değiştirilmez).
function WeaponLevel.Get(weapons: { [string]: Types.WeaponProgress }, id: string): Types.WeaponProgress
	return weapons[id] or NONE
end

-- Bu seviyenin hasar bonusu (0.02 = +%2).
function WeaponLevel.Bonus(level: number): number
	return SETTINGS.Weapons.DamagePerLevel * (level - 1)
end

-- Bir sonraki seviyenin altın maliyeti (en üst seviyede nil).
function WeaponLevel.UpgradeCost(id: string, level: number): number?
	if level >= SETTINGS.MaxLevel then
		return nil
	end
	local cost = SETTINGS.UpgradeCost
	local rarity = SETTINGS.Weapons.CostRarity[Config.Weapons[id].Rarity] or 1
	return math.floor(cost.Base * rarity * cost.Growth ^ (level - 1) + 0.5)
end

-- Bir sonraki seviyenin istediği kopya.
function WeaponLevel.CopiesNeeded(id: string, level: number): number
	return Equipment.CopiesNeeded(Config.Weapons[id].Rarity, level)
end

-- Fazla kopyanın altın değeri (silah en üst seviyedeyken).
function WeaponLevel.CopyValue(id: string): number
	return SETTINGS.Weapons.CopyGold[Config.Weapons[id].Rarity] or 0
end

-- Bu nadirlikte sandıktan çıkabilen silahlar (evrimler hariç), ID sırasıyla.
function WeaponLevel.DropIds(rarity: Types.Rarity): { string }
	local ids = {}
	for id, config in Config.Weapons do
		if not config.IsEvolution and config.Rarity == rarity then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	return ids
end

return WeaponLevel
