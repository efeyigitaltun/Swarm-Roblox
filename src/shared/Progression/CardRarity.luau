--!strict
-- Kart nadirliğini Luck statına göre çeker. Saf fonksiyonlar: sunucu çeker, istemci oranları gösterebilir.
--
-- Ağırlık(k) = RarityWeights[k] * (1 + Luck * LuckRarityScaling)^k   (k: Common = 0, Rare = 1, ...)
-- Luck 0'da taban ağırlıklar; Luck arttıkça nadir kartların payı büyür.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)

local CardRarity = {}

CardRarity.ORDER = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" } :: { Types.Rarity }

local function weightOf(index: number, luck: number): number
	local settings = Config.Progression
	local rarity = CardRarity.ORDER[index]
	local factor = math.max(1 + luck * settings.LuckRarityScaling, 0)
	return (settings.RarityWeights[rarity] or 0) * factor ^ (index - 1)
end

-- Nadirlik -> yüzde (toplam 100). UI'da oran göstermek için.
function CardRarity.Odds(luck: number): { [Types.Rarity]: number }
	local total = 0
	for i in CardRarity.ORDER do
		total += weightOf(i, luck)
	end
	local odds: { [Types.Rarity]: number } = {}
	for i, rarity in CardRarity.ORDER do
		odds[rarity] = if total > 0 then weightOf(i, luck) / total * 100 else 0
	end
	return odds
end

function CardRarity.Roll(random: Random, luck: number): Types.Rarity
	local total = 0
	for i in CardRarity.ORDER do
		total += weightOf(i, luck)
	end
	local roll = random:NextNumber() * total
	for i, rarity in CardRarity.ORDER do
		roll -= weightOf(i, luck)
		if roll < 0 then
			return rarity
		end
	end
	return "Common"
end

function CardRarity.BonusMultiplier(rarity: Types.Rarity): number
	return Config.Progression.RarityBonusMultiplier[rarity]
end

return CardRarity
