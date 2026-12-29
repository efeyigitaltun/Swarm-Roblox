--!strict
-- Soul atılma vuruşu: oyuncu baktığı yöne ability.Range kadar atılır, yolun ability.Radius yakınındaki her düşman bir kez
-- ability.Damage alır (onHit verilirse hasarı o verir). effectId verilirse yol boyunca halkaları çizilir.
-- Dönüş: yolun başı, sonu ve atılmanın süresi (oyuncu yoksa nil).
-- ability.Protection verilirse oyuncu atılırken ve atılma bittikten sonra o kadar sn hasar almaz.
-- ability.HoldTime verilirse vardığı yerde o kadar sn kıpırdamadan durur.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Types = require(ReplicatedStorage.Shared.Types)
local Targeting = require(ServerScriptService.Server.Core.Targeting)

local DASH_TIME = 0.15 -- sn; en az
local DASH_SPEED = 220 -- stud/sn; uzun atılma bu hızı aşmayacak kadar uzun sürer
local RINGS = 5 -- yol boyunca çizilen en az halka sayısı
local RING_GAP = 6 -- stud; uzun atılmada halkaların arası

local hits: { Types.Mob } = {}

return function(
	owner: Player,
	ability: Types.SoulAbility,
	ctx: Types.Context,
	source: Types.DamageSource,
	effectId: string?,
	multiplier: ((mob: Types.Mob) -> number)?,
	onHit: ((mob: Types.Mob, dashTime: number) -> ())?
): (Vector3?, Vector3?, number)
	local origin = ctx.GetPlayerPosition(owner)
	if origin == nil then
		return nil, nil, 0
	end
	local radius = ability.Radius or 0
	local facing = ctx.GetPlayerFacing(owner) or Vector3.zAxis
	local duration = math.max(DASH_TIME, (ability.Range or 0) / DASH_SPEED)
	local target = ctx.DashPlayer(owner, facing, ability.Range or 0, duration, nil, nil, ability.HoldTime)
	if ability.Protection then
		ctx.ProtectPlayer(owner, duration + ability.Protection)
	end
	local rings = if effectId then math.max(RINGS, math.ceil((target - origin).Magnitude / RING_GAP)) else 0
	for i = 1, rings do
		ctx.SpawnEffect({ EffectId = effectId :: string, Position = origin:Lerp(target, i / rings), Radius = radius })
	end
	for i = 1, Targeting.InLine(ctx, origin, target, radius, hits) do
		local mob = hits[i]
		if onHit then
			onHit(mob, duration)
		else
			ctx.DealDamage(mob, (ability.Damage or 0) * (if multiplier then multiplier(mob) else 1), source)
		end
	end
	return origin, target, duration
end
