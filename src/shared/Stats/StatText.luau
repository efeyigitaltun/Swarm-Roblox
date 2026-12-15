--!strict
-- Stat bonuslarının görünen metni: "Hasar +%5, Can +10". Oranlar yüzde, düz statlar sayı.
local Text = require(script.Parent.Parent.Localization.Text)
local Types = require(script.Parent.Parent.Types)

local StatText = {}

-- Düz sayı olarak gösterilen statlar (diğerleri oran: 0.03 = %3).
StatText.FLAT_STATS = table.freeze({ MaxHealth = true, PickupRange = true, ProjectileCount = true, Bounces = true })

function StatText.Format(bonuses: Types.StatBonuses): string
	local stats = {}
	for stat in bonuses do
		table.insert(stats, stat)
	end
	table.sort(stats)
	local parts = {}
	for _, stat in stats do
		local value = bonuses[stat]
		local shown = if StatText.FLAT_STATS[stat]
			then string.format("+%g", math.floor(value * 10 + 0.5) / 10)
			else string.format("+%%%g", math.floor(value * 1000 + 0.5) / 10)
		table.insert(parts, `{Text.Get("Stat." .. stat)} {shown}`)
	end
	return table.concat(parts, ", ")
end

return StatText
