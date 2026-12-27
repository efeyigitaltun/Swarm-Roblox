--!strict
-- Silahların bıraktığı süreli hasar (kanama, zehir): Config'teki DotPerSecond ve DotDuration. Aynı tür üst üste
-- binmez, süresi yenilenir (ctx.BurnMob). "_" ile başladığı için Content bunu silah saymaz.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Types = require(ReplicatedStorage.Shared.Types)
local WeaponBase = require(ServerScriptService.Server.Core.WeaponBase)

return function(
	weapon: WeaponBase.Weapon,
	ctx: Types.Context,
	level: Types.WeaponLevel,
	mob: Types.Mob,
	kind: string,
	effectId: string
)
	local perSecond = level.DotPerSecond or 0
	if perSecond > 0 and mob.Alive then
		ctx.BurnMob(mob, {
			Kind = kind,
			DamagePerSecond = perSecond,
			Duration = level.DotDuration or 0,
			Source = weapon.Source,
			EffectId = effectId,
		})
	end
end
