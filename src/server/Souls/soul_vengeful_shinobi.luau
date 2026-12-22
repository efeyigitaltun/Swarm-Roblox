--!strict
-- Vengeful Shinobi. Pasif: hasar alınca çevresini çarpar ve dondurur. Q: şimşekle atılır, bossa daha çok vurur.
-- Ulti: en kalabalık noktaya düşen dev ok.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Behaviors = require(ServerScriptService.Server.Core.Behaviors)
local DashStrike = require(ServerScriptService.Server.Core.DashStrike)
local Targeting = require(ServerScriptService.Server.Core.Targeting)

local hits: { Types.Mob } = {}

return Behaviors.soul({
	Id = "soul_vengeful_shinobi",
	OnHurt = function(owner, _passive, ctx, _attacker)
		ctx.GetSoulState(owner).Hurt = true
	end,
	Tick = function(owner, passive, ctx, _dt)
		local state = ctx.GetSoulState(owner)
		if not state.Hurt then
			return
		end
		state.Hurt = false
		local origin = ctx.GetPlayerPosition(owner)
		if origin == nil or ctx.Now() < (state.ReadyAt or 0) then
			return
		end
		state.ReadyAt = ctx.Now() + passive.Interval
		ctx.SpawnEffect({ EffectId = "LightningBurst", Position = origin, Radius = passive.Range })
		for i = 1, Targeting.InCircle(ctx, origin, passive.Range, hits) do
			ctx.FreezeMob(hits[i], passive.FreezeTime)
			ctx.DealDamage(hits[i], passive.Damage, state.Source)
		end
	end,
	Skill = function(owner, ability, _tier, ctx, source)
		return DashStrike(owner, ability, ctx, source, "LightningDash", function(mob)
			return if Config.Bosses[mob.TypeId] then 1 + (ability.BossDamage or 0) else 1
		end) ~= nil
	end,
	Ultimate = function(owner, ability, _tier, ctx, source)
		local origin = ctx.GetPlayerPosition(owner)
		local radius = ability.Radius or 0
		local spot = origin and Targeting.DensestSpot(ctx, origin, ability.Range or 0, radius)
		if spot == nil then
			return false
		end
		ctx.SpawnEffect({ EffectId = "GiantArrow", Position = spot, Radius = radius })
		for i = 1, Targeting.InCircle(ctx, spot, radius, hits) do
			ctx.DealDamage(hits[i], ability.Damage or 0, source)
		end
		return true
	end,
})
