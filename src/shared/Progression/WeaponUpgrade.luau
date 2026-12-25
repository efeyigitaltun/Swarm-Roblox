--!strict
-- Kalıcı silah yükseltmesi hesapları (Config/WeaponUpgrade). Saf modül: sunucu ve istemci aynı sonucu üretir.
--   BaseOf(id)          evrimin kök silahı (evrim değilse kendisi)
--   LevelOf(levels, id) profildeki seviye (kayıt yoksa 1, en fazla MaxLevel)
--   Bonus(level)        hasara eklenen oran (0.03 = +%3)
--   Cost(id, level)     bir sonraki seviyenin altın maliyeti (en üst seviyede nil)
local Config = require(script.Parent.Parent.Config)

local WeaponUpgrade = {}

local SETTINGS = Config.WeaponUpgrade

local baseOf: { [string]: string } = {}
local ids: { string } = {}
for id, weapon in Config.Weapons do
	if weapon.EvolvesInto then
		baseOf[weapon.EvolvesInto] = id
	end
	if not weapon.IsEvolution then
		table.insert(ids, id)
	end
end
table.sort(ids)

-- Yükseltilebilen silahlar (evrimler hariç), ID sırasıyla.
WeaponUpgrade.Ids = table.freeze(ids)

function WeaponUpgrade.BaseOf(id: string): string
	return baseOf[id] or id
end

function WeaponUpgrade.LevelOf(levels: { [string]: number }, id: string): number
	return math.clamp(levels[WeaponUpgrade.BaseOf(id)] or 1, 1, SETTINGS.MaxLevel)
end

function WeaponUpgrade.Bonus(level: number): number
	return SETTINGS.DamagePerLevel * (level - 1)
end

function WeaponUpgrade.Cost(id: string, level: number): number?
	local weapon = Config.Weapons[id]
	if weapon == nil or weapon.IsEvolution or level >= SETTINGS.MaxLevel then
		return nil
	end
	local cost = SETTINGS.UpgradeCost
	return math.floor(cost.Base * (cost.Rarity[weapon.Rarity] or 1) * cost.Growth ^ (level - 1) + 0.5)
end

return WeaponUpgrade
