--!strict
-- Soul roll mantığı (iş planı F3-1). Saf fonksiyonlar: sunucu çeker, istemci oranları gösterir,
-- testler sahte havuzla simüle eder.
--
-- Havuz: nadirlik -> o nadirlikteki Soul ID'leri (Config.Souls). Soul'u olmayan nadirlik çekilmez.
-- Pity: profildeki Pity tablosunda "<banner>:<nadirlik>" anahtarlı sayaçlar. Her roll'da sayaç 1 artar;
-- o nadirlik ya da üstü gelince sıfırlanır. Sayaç Every - 1'e ulaştıysa bu roll en az o nadirliktir.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local CardRarity = require(script.Parent.CardRarity)

local Gacha = {}

export type Pool = { [Types.Rarity]: { string } }
export type PityState = { [string]: number }

local ORDER = CardRarity.ORDER
Gacha.ORDER = ORDER
local RANK: { [Types.Rarity]: number } = {}
for i, rarity in ORDER do
	RANK[rarity] = i
end

function Gacha.Rank(rarity: Types.Rarity): number
	return RANK[rarity]
end

function Gacha.PityKey(bannerId: string, rarity: Types.Rarity): string
	return `{bannerId}:{rarity}`
end

-- Config.Souls'tan havuz (ID'ler sıralı: aynı tohumla aynı sonuç).
function Gacha.Pool(): Pool
	local pool: Pool = {}
	for id, soul in Config.Souls do
		local list = pool[soul.Rarity]
		if list == nil then
			list = {}
			pool[soul.Rarity] = list
		end
		table.insert(list, id)
	end
	for _, list in pool do
		table.sort(list)
	end
	return pool
end

-- minRank ve üstündeki, havuzda Soul'u olan nadirliklerin toplam ağırlığı.
local function totalWeight(banner: Types.GachaBanner, pool: Pool, minRank: number): number
	local total = 0
	for i, rarity in ORDER do
		if i >= minRank and pool[rarity] and #pool[rarity] > 0 then
			total += banner.RarityWeights[rarity] or 0
		end
	end
	return total
end

-- Oyuncuya gösterilen oranlar: nadirlik -> yüzde ve Soul -> yüzde (ikisinin de toplamı 100).
-- Pity'siz taban oranlardır; pity sadece şansı artırır.
function Gacha.Odds(bannerId: string, pool: Pool?): ({ [Types.Rarity]: number }, { [string]: number })
	local banner = Config.Gacha.Banners[bannerId]
	local souls = pool or Gacha.Pool()
	local total = totalWeight(banner, souls, 1)
	local rarities: { [Types.Rarity]: number } = {}
	local perSoul: { [string]: number } = {}
	if total <= 0 then
		return rarities, perSoul
	end
	for _, rarity in ORDER do
		local list = souls[rarity]
		if list and #list > 0 then
			local percent = (banner.RarityWeights[rarity] or 0) / total * 100
			rarities[rarity] = percent
			for _, id in list do
				perSoul[id] = percent / #list
			end
		end
	end
	return rarities, perSoul
end

local function pickRarity(random: Random, banner: Types.GachaBanner, pool: Pool, minRank: number): Types.Rarity?
	local total = totalWeight(banner, pool, minRank)
	if total <= 0 then
		return nil
	end
	local roll = random:NextNumber() * total
	local last: Types.Rarity? = nil
	for i, rarity in ORDER do
		if i >= minRank and pool[rarity] and #pool[rarity] > 0 then
			last = rarity
			roll -= banner.RarityWeights[rarity] or 0
			if roll < 0 then
				return rarity
			end
		end
	end
	return last
end

-- Tek roll. pity yerinde güncellenir. Havuz boşsa nil. minRarity: en az bu nadirlik (rehberin
-- bedava roll'u); o nadirlik ve üstünde Soul yoksa yok sayılır.
function Gacha.Roll(
	random: Random,
	bannerId: string,
	pity: PityState,
	pool: Pool?,
	minRarity: Types.Rarity?
): (string?, Types.Rarity?)
	local banner = Config.Gacha.Banners[bannerId]
	local souls = pool or Gacha.Pool()
	local minRank = 1
	if minRarity and totalWeight(banner, souls, RANK[minRarity]) > 0 then
		minRank = RANK[minRarity]
	end
	-- Garanti: sayacı dolan en yüksek pity kuralı.
	for _, rule in banner.Pity do
		local count = pity[Gacha.PityKey(bannerId, rule.Rarity)] or 0
		if
			count + 1 >= rule.Every
			and RANK[rule.Rarity] > minRank
			and totalWeight(banner, souls, RANK[rule.Rarity]) > 0
		then
			minRank = RANK[rule.Rarity]
		end
	end
	local rarity = pickRarity(random, banner, souls, minRank)
	if rarity == nil then
		return nil, nil
	end
	for _, rule in banner.Pity do
		local key = Gacha.PityKey(bannerId, rule.Rarity)
		pity[key] = if RANK[rarity] >= RANK[rule.Rarity] then 0 else (pity[key] or 0) + 1
	end
	local list = souls[rarity] :: { string }
	return list[random:NextInteger(1, #list)], rarity
end

return Gacha
