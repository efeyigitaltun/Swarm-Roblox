--!strict
-- Stat bonuslarının görünen metni: "Hasar +%5, Can +10" (İngilizce "+5%"). Oranlar yüzde, düz statlar sayı.
local Text = require(script.Parent.Parent.Localization.Text)
local Types = require(script.Parent.Parent.Types)

local StatText = {}

-- Düz sayı olarak gösterilen statlar (diğerleri oran: 0.03 = %3).
StatText.FLAT_STATS = table.freeze({ MaxHealth = true, PickupRange = true, ProjectileCount = true, Bounces = true })

-- Tek statın değeri: "+%5", "+10".
function StatText.Value(stat: string, value: number): string
	local sign = if value < 0 then "-" else "+"
	local magnitude = math.abs(value)
	return if StatText.FLAT_STATS[stat]
		then string.format("%s%g", sign, math.floor(magnitude * 10 + 0.5) / 10)
		else sign .. Text.Format("UI.Gacha.Percent", string.format("%g", math.floor(magnitude * 1000 + 0.5) / 10))
end

function StatText.Format(bonuses: Types.StatBonuses): string
	local stats = {}
	for stat in bonuses do
		table.insert(stats, stat)
	end
	table.sort(stats)
	local parts = {}
	for _, stat in stats do
		table.insert(parts, `{Text.Get("Stat." .. stat)} {StatText.Value(stat, bonuses[stat])}`)
	end
	return table.concat(parts, ", ")
end

return StatText
