--!strict
-- Lichtpfeil ve Echo Arrow'un hedef seçimi (Ekin): menzildeki en yüksek canlı `count` düşmana birer ok. Menzilde boss
-- varsa sadece bosslar hedeftir (tek bossa bütün oklar gider). Hedef oklardan azsa kalan oklar aynı hedeflere gider.
-- shoot(çıkış, yön, hedef) her ok için çağrılır. Hedef yoksa false. "_" ile başladığı için Content bunu silah saymaz.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local ShareShots = require(script.Parent._ShareShots)

local found: { Types.Mob } = {} -- FindMobsInRadius sonuç tablosu (tekrar kullanılır)
local targets: { Types.Mob } = {} -- seçilenler, canı yüksekten düşüğe (tekrar kullanılır)

return function(
	ctx: Types.Context,
	origin: Vector3,
	range: number,
	count: number,
	shoot: (from: Vector3, direction: Vector3, target: Types.Mob) -> ()
): boolean
	local total = ctx.FindMobsInRadius(origin, range, found)
	local hasBoss = false
	for i = 1, total do
		local mob = found[i]
		hasBoss = hasBoss or (mob.Alive and Config.Bosses[mob.TypeId] ~= nil)
	end
	local chosen = 0
	for i = 1, total do
		local mob = found[i]
		found[i] = nil :: any
		if not mob.Alive or (hasBoss and Config.Bosses[mob.TypeId] == nil) then
			continue
		end
		-- Sıralı yerine girer; en fazla count hedef tutulur.
		local at = chosen + 1
		while at > 1 and targets[at - 1].Health < mob.Health do
			at -= 1
		end
		if at <= count then
			chosen = math.min(chosen + 1, count)
			for slot = chosen, at + 1, -1 do
				targets[slot] = targets[slot - 1]
			end
			targets[at] = mob
		end
	end
	if chosen == 0 then
		return false
	end
	ShareShots(origin, targets, chosen, count, shoot)
	for i = 1, chosen do
		targets[i] = nil :: any
	end
	return true
end
