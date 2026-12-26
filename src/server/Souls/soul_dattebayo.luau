--!strict
-- Dattebayo. Pasif: canı azalınca bir süre yenilenir. Q: yakındaki takımla paylaşılan güç (can, hasar, saldırı hızı).
-- Ulti: baktığı yöne uçan, çevresindekileri kendine çeken, yolundakileri delen ve vardığı yerde
-- patlayan dev shuriken; değdiği düşman yavaşlar.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Behaviors = require(ServerScriptService.Server.Core.Behaviors)
local SoulShot = require(ServerScriptService.Server.Core.SoulShot)
local SoulSound = require(ServerScriptService.Server.Core.SoulSound)
local Targeting = require(ServerScriptService.Server.Core.Targeting)

local EFFECT_EVERY = 0.3 -- sn; efekt istemcide 0.35 sn yaşar
local skill = Config.Souls["soul_dattebayo"].Skill :: Types.SoulAbility
local ultimate = Config.Souls["soul_dattebayo"].Ultimate :: Types.SoulAbility
local BONUSES: Types.StatBonuses = {
	HealthRegen = skill.HealPerSecond or 0,
	Damage = skill.DamageBonus or 0,
	AttackSpeed = skill.AttackSpeed or 0,
}

local hits: { Types.Mob } = {}

local function blast(point: Vector3, ctx: Types.Context, source: Types.DamageSource)
	local radius = ultimate.BlastRadius or 0
	ctx.SpawnEffect({ EffectId = "SpiralShuriken", Position = point, Radius = radius })
	for i = 1, Targeting.InCircle(ctx, point, radius, hits) do
		ctx.DealDamage(hits[i], ultimate.BlastDamage or 0, source)
		ctx.SlowMob(hits[i], 1 - (ultimate.Slow or 0), ultimate.SlowDuration or 0)
	end
end

return Behaviors.soul({
	Id = "soul_dattebayo",
	Passive = function(owner, passive, _tier, ctx, dt)
		local state = ctx.GetSoulState(owner)
		local now = ctx.Now()
		if now >= (state.ReadyAt or 0) and ctx.GetHealthRatio(owner) < passive.Threshold then
			state.ReadyAt = now + passive.Interval
			state.HealUntil = now + passive.HealDuration
			SoulSound.Play(owner, "soul_dattebayo", "Passive", ctx)
		end
		if now < (state.HealUntil or 0) then
			ctx.HealPlayer(owner, passive.HealPerSecond * dt)
		end
	end,
	Tick = function(owner, _passive, ctx, dt)
		local state = ctx.GetSoulState(owner)
		local now = ctx.Now()
		local point: Vector3? = state.BlastPoint
		if point and now < state.BlastAt then
			-- Shuriken'in şu anki yeri: vardığı noktadan kalan yol kadar geride.
			local back = state.ShotDirection * (ultimate.ProjectileSpeed or 0) * (state.BlastAt - now)
			Targeting.Pull(ctx, point - back, ultimate.SpreadRange or 0, ultimate.Pull or 0, dt)
		elseif point then
			state.BlastPoint = nil
			blast(point, ctx, state.Source)
			SoulSound.Play(owner, "soul_dattebayo", "Blast", ctx)
		end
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
	Ultimate = function(owner, ability, _tier, ctx, source)
		local origin = ctx.GetPlayerPosition(owner)
		local target, flightTime = SoulShot(owner, ability, ctx, source, "SpiralShuriken")
		if origin == nil or target == nil then
			return false
		end
		local state = ctx.GetSoulState(owner)
		state.BlastPoint = target
		state.ShotDirection = (target - origin).Unit
		state.BlastAt = ctx.Now() + flightTime
		return true
	end,
})
