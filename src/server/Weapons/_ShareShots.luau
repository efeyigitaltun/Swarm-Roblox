--!strict
-- `count` mermiyi seçilmiş hedeflere (targets[1..found]) sırayla paylaştırır: her hedefe birer tane, hedef azsa
-- kalanlar baştan aynı hedeflere (üst üste binmesinler diye yanından çıkar, yine aynı hedefe yönelir).
-- shoot(çıkış, yön, hedef) her mermi için çağrılır. "_" ile başladığı için Content bunu silah saymaz.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)

local SIDE_STEP = 1.5 -- stud; aynı hedefe giden mermilerin yan aralığı (görsel düzen)

return function(
	origin: Vector3,
	targets: { Types.Mob },
	found: number,
	count: number,
	shoot: (from: Vector3, direction: Vector3, target: Types.Mob) -> ()
)
	for i = 1, count do
		local mob = targets[(i - 1) % found + 1]
		local target = mob.Position
		local path = Vector3.new(target.X - origin.X, 0, target.Z - origin.Z)
		local direction = if path.Magnitude > 0.1 then path.Unit else Vector3.zAxis
		local from = origin
		local lap = (i - 1) // found -- bu hedefe giden kaçıncı ek mermi: sıra sağdan ve soldan
		if lap > 0 and path.Magnitude > 3 then
			local side = if lap % 2 == 1 then (lap + 1) / 2 else -lap / 2
			from += Vector3.new(-direction.Z, 0, direction.X) * math.clamp(side * SIDE_STEP, -4, 4)
			direction = Vector3.new(target.X - from.X, 0, target.Z - from.Z).Unit
		end
		shoot(from, direction, mob)
	end
end
