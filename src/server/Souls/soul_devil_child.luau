--!strict
-- Devil Child. Pasif: aralıklarla en yakın düşmanları tutar. Q: çevresindeki düşmanları ezer ve tutar (boss tutulmaz).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Behaviors = require(ServerScriptService.Server.Core.Behaviors)
local SoulSound = require(ServerScriptService.Server.Core.SoulSound)
local Targeting = require(ServerScriptService.Server.Core.Targeting)

local hits: { Types.Mob } = {}

local function canHold(mob: Types.Mob): boolean
	return Config.Bosses[mob.TypeId] == nil
end

return Behaviors.soul({
	Id = "soul_devil_child",
	Passive = function(owner, passive, _tier, ctx, _dt)
		local state = ctx.GetSoulState(owner)
		local origin = ctx.GetPlayerPosition(owner)
		if origin == nil or ctx.Now() < (state.NextAt or 0) then
			return
		end
		local count = Targeting.Nearest(ctx, origin, passive.Range, passive.Targets, hits, canHold)
		if count == 0 then
			return
		end
		state.NextAt = ctx.Now() + passive.Interval
		SoulSound.Play(owner, "soul_devil_child", "Passive", ctx)
		for i = 1, count do
			ctx.FreezeMob(hits[i], passive.HoldTime)
			ctx.SpawnEffect({ EffectId = "HandBloom", Position = hits[i].Position, Radius = 2.5 })
		end
	end,
	Skill = function(owner, ability, _tier, ctx, source)
		local origin = ctx.GetPlayerPosition(owner)
		local range = ability.Range or 0
		local count = if origin then Targeting.InCircle(ctx, origin, range, hits) else 0
		if origin == nil or count == 0 then
			return false
		end
		ctx.SpawnEffect({ EffectId = "DevilChildCast", Position = origin, Radius = 1, Anchor = owner })
		ctx.SpawnEffect({ EffectId = "HandBloom", Position = origin, Radius = range })
		for i = 1, count do
			ctx.FreezeMob(hits[i], ability.FreezeTime or 0)
			ctx.DealDamage(hits[i], ability.Damage or 0, source)
		end
		return true
	end,
})
