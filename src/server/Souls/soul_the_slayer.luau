--!strict
-- The Slayer. Pasif: takımın run seviyesi arttıkça hasarı artar. Q: yelpaze gibi açılan, herkesi delen ışınlar.
-- Ulti: en kalabalık noktada süren cehennem alevi.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Behaviors = require(ServerScriptService.Server.Core.Behaviors)
local SoulZones = require(ServerScriptService.Server.Core.SoulZones)
local Targeting = require(ServerScriptService.Server.Core.Targeting)

local RINGS = 6 -- ışın boyunca çizilen halka sayısı

local hits: { Types.Mob } = {}

return Behaviors.soul({
	Id = "soul_the_slayer",
	DamageDealt = function(_owner, passive, ctx, _mob, _source)
		return 1 + math.min(passive.DamagePerLevel * ctx.GetRunLevel(), passive.MaxDamageBonus)
	end,
	Tick = function(owner, _passive, ctx, _dt)
		SoulZones.Step(ctx.GetSoulState(owner), ctx)
	end,
	Skill = function(owner, ability, _tier, ctx, source)
		local origin = ctx.GetPlayerPosition(owner)
		if origin == nil then
			return false
		end
		local facing = ctx.GetPlayerFacing(owner) or Vector3.zAxis
		local beams = ability.Targets or 1
		local radius = ability.Radius or 0
		local struck: { [Types.Mob]: boolean } = {} -- iri gövdeli bossa ışınların sadece biri işler (Ekin)
		for beam = 1, beams do
			local spread = if beams > 1 then (beam - 1) / (beams - 1) - 0.5 else 0
			local angle = math.rad((ability.Angle or 0) * spread)
			local cos, sin = math.cos(angle), math.sin(angle)
			local direction = Vector3.new(facing.X * cos - facing.Z * sin, 0, facing.X * sin + facing.Z * cos)
			local target = origin + direction * (ability.Range or 0)
			for i = 1, RINGS do
				ctx.SpawnEffect({ EffectId = "MagicBeam", Position = origin:Lerp(target, i / RINGS), Radius = radius })
			end
			for i = 1, Targeting.InLine(ctx, origin, target, radius, hits) do
				local mob = hits[i]
				if not struck[mob] then
					struck[mob] = Config.Bosses[mob.TypeId] ~= nil
					ctx.DealDamage(mob, ability.Damage or 0, source)
				end
			end
		end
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
			EffectId = "Hellfire",
			Rings = 1,
		}, ctx.Now())
		return true
	end,
})
