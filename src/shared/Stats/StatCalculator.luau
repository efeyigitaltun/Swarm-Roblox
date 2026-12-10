--!strict
-- Oyuncu statı hesabı (saf fonksiyonlar; sunucu hesaplar, istemci gösterebilir).
--
--   toplam = PlayerStats (taban) + her kaynağın bonusu (kart, ekipman, Soul)
--   sonra StatRules.Floors / Caps ile kırpılır.
--
-- Bonuslar TOPLANIR: { Damage = 0.1 } ve { Damage = 0.2 } -> Damage 0.3 (+%30).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)

local StatCalculator = {}

-- sources: StatBonuses listesi (sıra önemsiz). Yeni, dondurulmuş bir Stats tablosu döner.
function StatCalculator.Compute(sources: { Types.StatBonuses }): Types.Stats
	local stats: Types.Stats = table.clone(Config.PlayerStats)
	for _, bonuses in sources do
		for stat, value in bonuses do
			stats[stat] = (stats[stat] or 0) + value
		end
	end
	local rules = Config.StatRules
	for stat, value in stats do
		local floor = rules.Floors[stat]
		if floor and value < floor then
			value = floor
		end
		local cap = rules.Caps[stat]
		if cap and value > cap then
			value = cap
		end
		stats[stat] = value
	end
	return table.freeze(stats)
end

function StatCalculator.IsCapped(stats: Types.Stats, stat: Types.StatName): boolean
	local cap = Config.StatRules.Caps[stat]
	return cap ~= nil and (stats[stat] or 0) >= cap - 1e-9
end

-- Bonusun TÜM pozitif statları tavandaysa true: böyle bir kart artık işe yaramaz.
function StatCalculator.AllCapped(stats: Types.Stats, bonuses: Types.StatBonuses): boolean
	local any = false
	for stat, value in bonuses do
		if value > 0 then
			any = true
			if not StatCalculator.IsCapped(stats, stat) then
				return false
			end
		end
	end
	return any
end

-- Soul'un Tier'ına kadar toplam bonusu (Tier N'de 1..N toplanır).
function StatCalculator.SoulBonuses(soulId: string, tier: number): Types.StatBonuses
	local config = Config.Souls[soulId]
	local result: Types.StatBonuses = {}
	if config == nil then
		return result
	end
	for i = 1, math.min(tier, #config.Tiers) do
		for stat, value in config.Tiers[i] do
			result[stat] = (result[stat] or 0) + value
		end
	end
	return result
end

return StatCalculator
