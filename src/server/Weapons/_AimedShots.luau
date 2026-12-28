--!strict
-- Her mermi doğrudan bir düşmana: en yakın `count` düşmana birer tane, düşman azsa kalanlar baştan aynı düşmanlara
-- (_ShareShots). shoot(çıkış, yön, hedef) her mermi için çağrılır.
-- Menzilde kimse yoksa false. "_" ile başladığı için Content bunu silah saymaz.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Types = require(ReplicatedStorage.Shared.Types)
local Targeting = require(ServerScriptService.Server.Core.Targeting)
local ShareShots = require(script.Parent._ShareShots)

local targets: { Types.Mob } = {} -- tekrar kullanılan sonuç tablosu

return function(
	ctx: Types.Context,
	origin: Vector3,
	range: number,
	count: number,
	shoot: (from: Vector3, direction: Vector3, target: Types.Mob) -> ()
): boolean
	local found = Targeting.Nearest(ctx, origin, range, count, targets)
	if found == 0 then
		return false
	end
	ShareShots(origin, targets, found, count, shoot)
	return true
end
