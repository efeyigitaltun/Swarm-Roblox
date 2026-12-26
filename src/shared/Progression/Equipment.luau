--!strict
-- Ekipman hesapları (Config/Equipment). Saf modül: sunucu ve istemci aynı sonucu üretir.
--   Stats(item)        statlar (kayda yazılmaz; aynı item, aynı seviye = aynı statlar)
--   UpgradeCost(item)  bir sonraki seviyenin altın maliyeti (en üst seviyede nil)
--   CopiesNeeded(...)  bir sonraki seviyenin istediği kopya (silahlar da kullanır)
--   SellValue(item)    altına çevirme değeri
--   NewItem(...)       chest'ten ilk kez çıkan item (tekil Seed ile)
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
	local count = math.min(SETTINGS.StatsPerRarity[item.Rarity] or 1, #config.StatPool)
	local power = (SETTINGS.RarityPower[item.Rarity] or 1) * (1 + SETTINGS.LevelPower * (item.Level - 1))
	for index = 1, count do
		local stat = config.StatPool[index]
		local range = SETTINGS.StatRanges[stat]
		bonuses[stat] = round((range.Min + range.Max) / 2 * power)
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

-- Bu seviyeden bir sonrakine geçmek için gereken kopya.
function Equipment.CopiesNeeded(rarity: Types.Rarity, level: number): number
	local list = SETTINGS.Copies[rarity]
	return if list then list[level] or 0 else 0
end

-- Tek kopyanın altın değeri.
function Equipment.CopyValue(rarity: Types.Rarity): number
	return SETTINGS.SellGold[rarity] or 0
end

-- Item'ın kendisinin altın değeri (yedek kopyalar hariç).
function Equipment.SellValue(item: Types.Item): number
	local spent = 0
	for level = 1, item.Level - 1 do
		spent += costAt(item.Rarity, level)
	end
	return Equipment.CopyValue(item.Rarity) + math.floor(spent * SETTINGS.SellRefund)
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

-- Chest'ten çıkan item'ın ID'si: verilen nadirlikteki item'lardan biri (eşit şans).
function Equipment.RollId(random: Random, rarity: Types.Rarity): string
	local ids = Equipment.DropIds(rarity)
	return ids[random:NextInteger(1, #ids)]
end

-- Yeni item, Seviye 1. usedSeeds'te olmayan bir Seed seçer ve onu usedSeeds'e ekler (Seed profilde item'ın kimliğidir).
function Equipment.NewItem(
	random: Random,
	id: string,
	rarity: Types.Rarity,
	usedSeeds: { [number]: boolean }
): Types.Item
	local seed = random:NextInteger(1, 2 ^ 31 - 1)
	while usedSeeds[seed] do
		seed = random:NextInteger(1, 2 ^ 31 - 1)
	end
	usedSeeds[seed] = true
	return { Id = id, Rarity = rarity, Level = 1, Seed = seed, Copies = 0 }
end

return Equipment
