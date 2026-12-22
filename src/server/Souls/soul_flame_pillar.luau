--!strict
-- Flame Pillar. Pasif: canı azaldıkça hasarı artar. Q: atılır, yolu yanar. Ulti: baktığı yönde önünde süren alev.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Behaviors = require(ServerScriptService.Server.Core.Behaviors)
local DashStrike = require(ServerScriptService.Server.Core.DashStrike)
local SoulZones = require(ServerScriptService.Server.Core.SoulZones)
local Targeting = require(ServerScriptService.Server.Core.Targeting)

local TICK = 0.5 -- sn; ulti alevinin hasar aralığı
local EFFECT_EVERY = 0.3 -- sn; efekt istemcide 0.35 sn yaşar
local RINGS = 3
local ultimate = Config.Souls["soul_flame_pillar"].Ultimate :: Types.SoulAbility

local hits: { Types.Mob } = {}

return Behaviors.soul({
	Id = "soul_flame_pillar",
	DamageDealt = function(owner, passive, ctx, _mob, _source)
		return 1 + passive.MaxDamageBonus * (1 - math.clamp(ctx.GetHealthRatio(owner), 0, 1))
	end,
	Tick = function(owner, _passive, ctx, _dt)
		local state = ctx.GetSoulState(owner)
		SoulZones.Step(state, ctx)
		local origin = ctx.GetPlayerPosition(owner)
		if origin == nil or state.ChargeUntil == nil then
			return
		end
		local now = ctx.Now()
		local halfWidth = (ultimate.Width or 0) / 2
		local range = ultimate.Range or 0
		local facing = ctx.GetPlayerFacing(owner) or Vector3.zAxis
		if now >= state.ChargeEffect then
			state.ChargeEffect = now + EFFECT_EVERY
			for i = 1, RINGS do
				ctx.SpawnEffect({
					EffectId = "FlameCharge",
					Position = origin + facing * (range * (i - 0.5) / RINGS),
					Radius = halfWidth,
					Anchor = owner,
				})
			end
		end
		if now >= state.ChargeTick then
			state.ChargeTick += TICK
			-- Şerit oyuncunun önünde başlar; arkasındaki düşman yanmaz.
			local from = origin + facing * halfWidth
			local to = origin + facing * math.max(range - halfWidth, halfWidth)
			for i = 1, Targeting.InLine(ctx, from, to, halfWidth, hits) do
				ctx.DealDamage(hits[i], (ultimate.DamagePerSecond or 0) * TICK, state.Source)
			end
		end
		if state.ChargeTick > state.ChargeUntil + 1e-3 then
			state.ChargeUntil = nil
		end
	end,
	Skill = function(owner, ability, _tier, ctx, source)
		local from, to = DashStrike(owner, ability, ctx, source, "FlameDash")
		if from == nil or to == nil then
			return false
		end
		SoulZones.Add(ctx.GetSoulState(owner), {
			From = from,
			To = to,
			Radius = ability.Radius or 0,
			DamagePerSecond = ability.BurnPerSecond or 0,
			Until = ctx.Now() + (ability.TrailDuration or 0),
			EffectId = "FlameDash",
			Rings = 4,
		}, ctx.Now())
		return true
	end,
	Ultimate = function(owner, ability, _tier, ctx, _source)
		local state = ctx.GetSoulState(owner)
		local now = ctx.Now()
		state.ChargeUntil = now + (ability.Duration or 0)
		state.ChargeTick = now + TICK
		state.ChargeEffect = now
		return true
	end,
})
