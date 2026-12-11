--!strict
-- Chest tipi çekme ve gösterilen oranlar (Config/Chests). Saf modül: sunucu çeker, istemci oranları
-- gösterir. Sayı: Count(kaynak toplamı, zorluk çarpanı).
local Config = require(script.Parent.Parent.Config)
local Gacha = require(script.Parent.Gacha)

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

-- Chest'ten çıkan item'ın oranları (nadirlik chest'in nadirliğidir; item eşit şansla, Equipment.NewItem).
function Chests.ItemOdds(): Odds
	local ids = {}
	for id in Config.Items do
		table.insert(ids, id)
	end
	table.sort(ids)
	local list = {}
	for _, id in ids do
		table.insert(list, { Id = id, Percent = 100 / #ids })
	end
	return list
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
