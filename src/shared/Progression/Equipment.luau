--!strict
-- Ekipman hesapları (Config/Equipment). Saf modül: sunucu ve istemci aynı sonucu üretir.
--   Stats(item)        tohumdan statlar (kayda yazılmaz)
--   UpgradeCost(item)  bir sonraki seviyenin altın maliyeti (en üst seviyede nil)
--   SellValue(item)    altına çevirme değeri
--   NewItem(...)       chest'ten çıkan item (tekil tohumla)
local Config = require(script.Parent.Parent.Config)
local Gacha = require(script.Parent.Gacha)
local Types = require(script.Parent.Parent.Types)

local Equipment = {}

local SETTINGS = Config.Equipment

local function round(value: number): number
	return math.floor(value * 1000 + 0.5) / 1000
end

function Equipment.Stats(item: Types.Item): Types.StatBonuses
	local config = Config.Items[item.Id]
	local bonuses: Types.StatBonuses = {}
	if config == nil then
		return bonuses
	end
	local random = Random.new(item.Seed)
	local pool = table.clone(config.StatPool)
	local count = math.min(SETTINGS.StatsPerRarity[item.Rarity] or 1, #pool)
	local power = (SETTINGS.RarityPower[item.Rarity] or 1) * (1 + SETTINGS.LevelPower * (item.Level - 1))
	for _ = 1, count do
		local stat = table.remove(pool, random:NextInteger(1, #pool)) :: Types.StatName
		local range = SETTINGS.StatRanges[stat]
		bonuses[stat] = round((range.Min + (range.Max - range.Min) * random:NextNumber()) * power)
	end
	return bonuses
end

-- Birden çok item'ın statlarının toplamı.
function Equipment.Total(items: { Types.Item }): Types.StatBonuses
	local total: Types.StatBonuses = {}
	for _, item in items do
		for stat, value in Equipment.Stats(item) do
			total[stat] = round((total[stat] or 0) + value)
		end
	end
	return total
end

local function costAt(rarity: Types.Rarity, level: number): number
	local cost = SETTINGS.UpgradeCost
	return math.floor(cost.Base * (cost.Rarity[rarity] or 1) * cost.Growth ^ (level - 1) + 0.5)
end

function Equipment.UpgradeCost(item: Types.Item): number?
	if item.Level >= SETTINGS.MaxLevel then
		return nil
	end
	return costAt(item.Rarity, item.Level)
end

function Equipment.SellValue(item: Types.Item): number
	local spent = 0
	for level = 1, item.Level - 1 do
		spent += costAt(item.Rarity, level)
	end
	return (SETTINGS.SellGold[item.Rarity] or 0) + math.floor(spent * SETTINGS.SellRefund)
end

-- Nadirlik sırası (Common 1 ... Mythic 5).
function Equipment.Rank(rarity: Types.Rarity): number
	return Gacha.Rank(rarity)
end

-- Bu nadirlikte chest'ten çıkabilen item'lar (Retired olanlar hariç), ID sırasıyla.
function Equipment.DropIds(rarity: Types.Rarity): { string }
	local ids = {}
	for id, config in Config.Items do
		if not config.Retired and config.Rarity == rarity then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	return ids
end

-- Chest'ten çıkan yeni item: verilen nadirlikteki item'lardan biri (eşit şans), Seviye 1. usedSeeds'te olmayan
-- tohum seçer ve onu usedSeeds'e ekler (tohum profilde item'ın kimliğidir).
function Equipment.NewItem(random: Random, rarity: Types.Rarity, usedSeeds: { [number]: boolean }): Types.Item
	local ids = Equipment.DropIds(rarity)
	local seed = random:NextInteger(1, 2 ^ 31 - 1)
	while usedSeeds[seed] do
		seed = random:NextInteger(1, 2 ^ 31 - 1)
	end
	usedSeeds[seed] = true
	return { Id = ids[random:NextInteger(1, #ids)], Rarity = rarity, Level = 1, Seed = seed }
end

return Equipment
