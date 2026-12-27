--!strict
-- Her mermi doğrudan bir düşmana: en yakın `count` düşmana birer tane, düşman azsa kalanlar baştan aynı düşmanlara
-- (üst üste binmesinler diye yanından çıkar, yine aynı düşmana yönelir). shoot(çıkış, yön) her mermi için çağrılır.
-- Menzilde kimse yoksa false. "_" ile başladığı için Content bunu silah saymaz.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Types = require(ReplicatedStorage.Shared.Types)
local Targeting = require(ServerScriptService.Server.Core.Targeting)

local SIDE_STEP = 1.5 -- stud; aynı düşmana giden mermilerin yan aralığı (görsel düzen)

local targets: { Types.Mob } = {} -- tekrar kullanılan sonuç tablosu

return function(
	ctx: Types.Context,
	origin: Vector3,
	range: number,
	count: number,
	shoot: (from: Vector3, direction: Vector3) -> ()
): boolean
	local found = Targeting.Nearest(ctx, origin, range, count, targets)
	if found == 0 then
		return false
	end
	for i = 1, count do
		local target = targets[(i - 1) % found + 1].Position
		local path = Vector3.new(target.X - origin.X, 0, target.Z - origin.Z)
		local direction = if path.Magnitude > 0.1 then path.Unit else Vector3.zAxis
		local from = origin
		local lap = (i - 1) // found -- bu düşmana giden kaçıncı ek mermi: sıra sağdan ve soldan
		if lap > 0 and path.Magnitude > 3 then
			local side = if lap % 2 == 1 then (lap + 1) / 2 else -lap / 2
			from += Vector3.new(-direction.Z, 0, direction.X) * math.clamp(side * SIDE_STEP, -4, 4)
			direction = Vector3.new(target.X - from.X, 0, target.Z - from.Z).Unit
		end
		shoot(from, direction)
	end
	return true
end
