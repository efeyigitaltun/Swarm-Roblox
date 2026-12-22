--!strict
-- Oyuncu saldırısının stat kuralları: hasar çarpanı, krit, mermi yarıçapı ve ek sekme. Run motoru
-- (SwarmService) ve lobideki antrenman alanı (TrainingService) aynı hesabı buradan kullanır, yani
-- kuklada görülen hasar run'dakiyle aynıdır.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)

local PlayerAttack = {}

-- Taban hasara Damage statı, krit ve (bossa karşı) BossDamage uygular. Dönüş: hasar, kritik mi.
function PlayerAttack.Roll(baseDamage: number, stats: Types.Stats, targetId: string, random: Random): (number, boolean)
	local damage = baseDamage * math.max(1 + (stats.Damage or 0), 0)
	local crit = random:NextNumber() < (stats.CritChance or 0)
	if crit then
		damage *= math.max(stats.CritDamage or 1, 1)
	end
	if Config.Bosses[targetId] then
		damage *= 1 + math.max(stats.BossDamage or 0, 0)
	end
	return damage, crit
end

-- Oyuncu mermisi (spec yerinde değişir):
--   Bounces statı: ek sekme (silahın kendi sekmesine eklenir).
--   Area statı (Expanse kartı): vuruş yarıçapı da büyür (Ekin). Görsel boyu değişmez.
function PlayerAttack.PrepareProjectile(spec: Types.ProjectileSpec, stats: Types.Stats)
	spec.HitRadius *= 1 + (stats.Area or 0)
	local extra = math.floor(stats.Bounces or 0)
	if extra > 0 then
		spec.Bounces = (spec.Bounces or 0) + extra
		if (spec.BounceRange or 0) <= 0 then
			spec.BounceRange = Config.StatRules.BounceRange
		end
	end
end

return PlayerAttack
