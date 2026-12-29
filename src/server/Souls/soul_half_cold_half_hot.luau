--!strict
-- Half-Cold Half-Hot. Pasif: vuruşları sırayla yavaşlatır ve yakar. Q: önündeki alanı dondurur, buz çözülürken aynı alanı yakar.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Behaviors = require(ServerScriptService.Server.Core.Behaviors)
local SoulSound = require(ServerScriptService.Server.Core.SoulSound)
local Targeting = require(ServerScriptService.Server.Core.Targeting)

local skill = Config.Souls["soul_half_cold_half_hot"].Skill :: Types.SoulAbility

local hits: { Types.Mob } = {}

return Behaviors.soul({
	Id = "soul_half_cold_half_hot",
	OnHit = function(owner, passive, ctx, mob, _source)
		local state = ctx.GetSoulState(owner)
		state.Fire = not state.Fire
		if state.Fire then
			ctx.BurnMob(mob, {
				Kind = "HalfFire",
				DamagePerSecond = passive.BurnPerSecond,
				Duration = passive.BurnDuration,
				Source = state.Source,
				EffectId = "FireBloom",
			})
		else
			ctx.SlowMob(mob, 1 - passive.Slow, passive.SlowDuration)
		end
	end,
	Tick = function(owner, _passive, ctx, _dt)
		local state = ctx.GetSoulState(owner)
		if state.FireAt == nil or ctx.Now() < state.FireAt then
			return
		end
		state.FireAt = nil
		SoulSound.Play(owner, "soul_half_cold_half_hot", "Blast", ctx)
		local range = skill.Range or 0
		ctx.SpawnEffect({
			EffectId = "FireBloom",
			Position = state.Origin + state.Facing * (range / 2),
			Radius = range / 2,
			Direction = state.Facing,
		})
		for i = 1, Targeting.InArc(ctx, state.Origin, state.Facing, range, skill.Angle or 360, hits) do
			ctx.DealDamage(hits[i], skill.Damage or 0, state.Source)
		end
	end,
	Skill = function(owner, ability, _tier, ctx, _source)
		local origin = ctx.GetPlayerPosition(owner)
		if origin == nil then
			return false
		end
		local facing = ctx.GetPlayerFacing(owner) or Vector3.zAxis
		local range, freezeTime = ability.Range or 0, ability.FreezeTime or 0
		local count = Targeting.InArc(ctx, origin, facing, range, ability.Angle or 360, hits)
		if count == 0 then
			return false
		end
		ctx.SpawnEffect({ EffectId = "HalfColdCast", Position = origin, Radius = 1, Anchor = owner })
		ctx.SpawnEffect({
			EffectId = "IceBloom",
			Position = origin + facing * (range / 2),
			Radius = range / 2,
			Direction = facing,
		})
		for i = 1, count do
			ctx.FreezeMob(hits[i], freezeTime)
		end
		local state = ctx.GetSoulState(owner)
		state.Origin, state.Facing = origin, facing
		state.FireAt = ctx.Now() + freezeTime
		return true
	end,
})
