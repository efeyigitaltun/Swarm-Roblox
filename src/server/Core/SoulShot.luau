--!strict
-- Soul mermisi: oyuncunun baktığı yöne ability.Range kadar gider, ability.Width genişliğindeki yolunda değdiği her düşmana
-- bir kez ability.Damage verir ve durmadan deler. onHit verilirse delmez: ilk düşmanda durur, hasarı onHit verir.
-- Dönüş: hiçbir şeye çarpmazsa merminin duracağı nokta ve uçuş süresi (oyuncu yoksa nil).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)

return function(
	owner: Player,
	ability: Types.SoulAbility,
	ctx: Types.Context,
	source: Types.DamageSource,
	visualId: string,
	onHit: ((mob: Types.Mob) -> ())?
): (Vector3?, number)
	local origin = ctx.GetPlayerPosition(owner)
	if origin == nil then
		return nil, 0
	end
	local facing = ctx.GetPlayerFacing(owner) or Vector3.zAxis
	local range, speed = ability.Range or 0, ability.ProjectileSpeed or 1
	ctx.SpawnProjectile({
		Origin = origin,
		Direction = facing,
		Speed = speed,
		Range = range,
		Pierce = if onHit then 1 else math.huge,
		Damage = if onHit then 0 else ability.Damage or 0,
		OnHit = onHit,
		-- Motor mermileri Area statıyla büyütür; Soul yeteneklerinin alanı sabittir.
		HitRadius = (ability.Width or 0) / 2 / (1 + (ctx.GetStats(owner).Area or 0)),
		VisualId = visualId,
	}, source)
	return origin + facing * range, range / speed
end
