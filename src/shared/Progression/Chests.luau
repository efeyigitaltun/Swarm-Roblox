--!strict
-- Chest tipi çekme ve gösterilen oranlar (Config/Chests). Saf modül: sunucu çeker, istemci oranları
-- gösterir. Sayı: Count(kaynak toplamı, zorluk çarpanı).
local Config = require(script.Parent.Parent.Config)
local Equipment = require(script.Parent.Equipment)
local Gacha = require(script.Parent.Gacha)
local Types = require(script.Parent.Parent.Types)
local WeaponLevel = require(script.Parent.WeaponLevel)

local Chests = {}

export type Odds = { { Id: string, Percent: number } }

-- Chest tipleri, nadirliğe göre (düşükten yükseğe).
function Chests.Order(): { string }
	local ids = {}
	for id in Config.Chests.Types do
		table.insert(ids, id)
	end
	table.sort(ids, function(a, b)
		local ra, rb = Gacha.Rank(Config.Chests.Types[a].Rarity), Gacha.Rank(Config.Chests.Types[b].Rarity)
		if ra ~= rb then
			return ra < rb
		end
		return a < b
	end)
	return ids
end

-- Chest'in garanti item'ının oranları (kendi nadirliğindeki item'lar eşit şansla, Equipment.NewItem).
function Chests.ItemOdds(chestId: string): Odds
	local ids = Equipment.DropIds(Config.Chests.Types[chestId].Rarity)
	local list = {}
	for _, id in ids do
		table.insert(list, { Id = id, Percent = 100 / #ids })
	end
	return list
end

-- Fazladan item'ın nadirlik yüzdeleri (yüksekten düşüğe); her biri ayrı çekilir.
function Chests.BonusOdds(chestId: string): { { Rarity: Types.Rarity, Percent: number } }
	local bonus = Config.Chests.Types[chestId].Bonus or {}
	local list = {}
	for i = #Gacha.ORDER, 1, -1 do
		local rarity = Gacha.ORDER[i]
		local chance = bonus[rarity] or 0
		if chance > 0 then
			table.insert(list, { Rarity = rarity, Percent = chance * 100 })
		end
	end
	return list
end

-- Fazladan çıkan item'ların nadirlikleri (her nadirlik ayrı çekilir; boş olabilir).
function Chests.RollBonus(random: Random, chestId: string): { Types.Rarity }
	local rolled: { Types.Rarity } = {}
	for _, odds in Chests.BonusOdds(chestId) do
		if random:NextNumber() * 100 < odds.Percent then
			table.insert(rolled, odds.Rarity)
		end
	end
	return rolled
end

-- Chest'ten çıkan bir silahın nadirlik yüzdeleri (yüksekten düşüğe, toplam 100) ve o nadirlikteki silahlar. Kaç silah
-- çıkacağı WeaponChances'ta.
function Chests.WeaponOdds(chestId: string): { { Rarity: Types.Rarity, Percent: number, Ids: { string } } }
	local weapon = Config.Chests.Types[chestId].Weapon
	local total = 0
	for _, weight in weapon.Rarities do
		total += weight
	end
	local list = {}
	for i = #Gacha.ORDER, 1, -1 do
		local rarity = Gacha.ORDER[i]
		local weight = weapon.Rarities[rarity] or 0
		if weight > 0 then
			table.insert(list, {
				Rarity = rarity,
				Percent = weight / total * 100,
				Ids = WeaponLevel.DropIds(rarity),
			})
		end
	end
	return list
end

-- En az 1, 2, 3... silah çıkma yüzdeleri.
function Chests.WeaponChances(chestId: string): { number }
	local list = {}
	for i, chance in Config.Chests.Types[chestId].Weapon.Chances do
		list[i] = chance * 100
	end
	return list
end

-- Chest'ten çıkan silahların ID'leri (boş olabilir; aynı silah iki kez çıkabilir).
function Chests.RollWeapons(random: Random, chestId: string): { string }
	local ids = {}
	local odds = Chests.WeaponOdds(chestId)
	local count = random:NextNumber() * 100
	for _, chance in Chests.WeaponChances(chestId) do
		if count >= chance then
			break
		end
		local roll = random:NextNumber() * 100
		for index, entry in odds do
			roll -= entry.Percent
			if roll < 0 or index == #odds then
				table.insert(ids, entry.Ids[random:NextInteger(1, #entry.Ids)])
				break
			end
		end
	end
	return ids
end

-- Her chest tipinin yüzdesi (toplam 100).
function Chests.Odds(): Odds
	local total = 0
	for _, chest in Config.Chests.Types do
		total += chest.Weight
	end
	local list = {}
	for _, id in Chests.Order() do
		local weight = Config.Chests.Types[id].Weight
		if weight > 0 then
			table.insert(list, { Id = id, Percent = weight / total * 100 })
		end
	end
	return list
end

-- Kazanılan kaynak puanı ve zorluk çarpanından chest sayısı (en yakın tam sayı).
function Chests.Count(points: number, multiplier: number): number
	return math.max(math.floor(points * multiplier + 0.5), 0)
end

-- Tek chest tipi çeker.
function Chests.Roll(random: Random): string
	local total = 0
	for _, chest in Config.Chests.Types do
		total += chest.Weight
	end
	local roll = random:NextNumber() * total
	local order = Chests.Order()
	for _, id in order do
		roll -= Config.Chests.Types[id].Weight
		if roll < 0 then
			return id
		end
	end
	return order[#order]
end

return Chests
