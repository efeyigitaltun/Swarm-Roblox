--!strict
-- Dattebayo. Pasif: canı azalınca bir süre yenilenir. Q: yakındaki takımla paylaşılan güç (can, hasar, saldırı hızı).
-- Ulti: en kalabalık noktada dönen dev shuriken.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Behaviors = require(ServerScriptService.Server.Core.Behaviors)
local SoulZones = require(ServerScriptService.Server.Core.SoulZones)
local Targeting = require(ServerScriptService.Server.Core.Targeting)

local EFFECT_EVERY = 0.3 -- sn; efekt istemcide 0.35 sn yaşar
local skill = Config.Souls["soul_dattebayo"].Skill :: Types.SoulAbility
local BONUSES: Types.StatBonuses = {
	HealthRegen = skill.HealPerSecond or 0,
	Damage = skill.DamageBonus or 0,
	AttackSpeed = skill.AttackSpeed or 0,
}

return Behaviors.soul({
	Id = "soul_dattebayo",
	Passive = function(owner, passive, _tier, ctx, dt)
		local state = ctx.GetSoulState(owner)
		local now = ctx.Now()
		if now >= (state.ReadyAt or 0) and ctx.GetHealthRatio(owner) < passive.Threshold then
			state.ReadyAt = now + passive.Interval
			state.HealUntil = now + passive.HealDuration
		end
		if now < (state.HealUntil or 0) then
			ctx.HealPlayer(owner, passive.HealPerSecond * dt)
		end
	end,
	Tick = function(owner, _passive, ctx, _dt)
		local state = ctx.GetSoulState(owner)
		SoulZones.Step(state, ctx)
		local now = ctx.Now()
		if state.Shared and now < state.SharedUntil then
			if now >= state.SharedEffect then
				state.SharedEffect = now + EFFECT_EVERY
				for _, player in state.Shared :: { Player } do
					local position = ctx.GetPlayerPosition(player)
					if position then
						ctx.SpawnEffect({ EffectId = "ChakraShare", Position = position, Radius = 3, Anchor = player })
					end
				end
			end
		else
			state.Shared = nil
		end
	end,
	Skill = function(owner, ability, _tier, ctx, _source)
		local origin = ctx.GetPlayerPosition(owner)
		if origin == nil then
			return false
		end
		local range, duration = ability.Range or 0, ability.Duration or 0
		local shared: { Player } = {}
		for _, player in ctx.GetPlayers() do
			local position = ctx.GetPlayerPosition(player)
			if position then
				local dx, dz = position.X - origin.X, position.Z - origin.Z
				if dx * dx + dz * dz <= range * range then
					table.insert(shared, player)
					ctx.BuffPlayer(player, "soul_dattebayo", BONUSES, duration)
				end
			end
		end
		local state = ctx.GetSoulState(owner)
		state.Shared = shared
		state.SharedUntil = ctx.Now() + duration
		state.SharedEffect = ctx.Now()
		return true
	end,
	Ultimate = function(owner, ability, _tier, ctx, _source)
		local origin = ctx.GetPlayerPosition(owner)
		local radius = ability.Radius or 0
		local spot = origin and Targeting.DensestSpot(ctx, origin, ability.Range or 0, radius)
		if spot == nil then
			return false
		end
		SoulZones.Add(ctx.GetSoulState(owner), {
			From = spot,
			To = spot,
			Radius = radius,
			DamagePerSecond = ability.DamagePerSecond or 0,
			Until = ctx.Now() + (ability.Duration or 0),
			EffectId = "SpiralShuriken",
			Rings = 1,
		}, ctx.Now())
		return true
	end,
})
