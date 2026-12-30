--!strict
-- Godspeed Assassin. Pasif: aralıklarla bir darbeden kaçar ve vuranı çarpar. Q: zincirlenen şimşek.
-- Ulti: çok hızlanır, az hasar alır, yanından geçtiği düşmanları çarpar.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Behaviors = require(ServerScriptService.Server.Core.Behaviors)
local SoulSound = require(ServerScriptService.Server.Core.SoulSound)
local Targeting = require(ServerScriptService.Server.Core.Targeting)

local config = Config.Souls["soul_godspeed_assassin"]
local ultimate = config.Ultimate :: Types.SoulAbility
local BONUSES: Types.StatBonuses = { MoveSpeed = ultimate.MoveSpeed or 0, AttackSpeed = ultimate.AttackSpeed or 0 }

local hits: { Types.Mob } = {}
local chained: { [Types.Mob]: boolean } = {}

local function notChained(mob: Types.Mob): boolean
	return not chained[mob]
end

return Behaviors.soul({
	Id = "soul_godspeed_assassin",
	BlocksHit = function(owner, passive, ctx, source)
		local state = ctx.GetSoulState(owner)
		local now = ctx.Now()
		if now < (state.ReadyAt or 0) then
			return false
		end
		state.ReadyAt = now + passive.Interval
		SoulSound.Play(owner, "soul_godspeed_assassin", "Passive", ctx)
		local attacker = source.Mob
		if attacker and attacker.Alive and attacker.Uid == source.MobUid then
			ctx.SpawnEffect({ EffectId = "GodspeedSpark", Position = attacker.Position, Radius = 3 })
			ctx.DealDamage(attacker, passive.Damage, state.Source)
		end
		return true
	end,
	Tick = function(owner, _passive, ctx, _dt)
		local state = ctx.GetSoulState(owner)
		local now = ctx.Now()
		if state.SpeedUntil == nil then
			return
		end
		if now >= state.SpeedUntil then
			state.SpeedUntil, state.Shocked = nil, nil
			return
		end
		local origin = ctx.GetPlayerPosition(owner)
		if origin == nil then
			return
		end
		local shocked: { [number]: number } = state.Shocked -- mob Uid'si -> yeniden çarpılabileceği an
		for i = 1, Targeting.InCircle(ctx, origin, ultimate.Radius or 0, hits) do
			local mob = hits[i]
			if now >= (shocked[mob.Uid] or 0) then
				shocked[mob.Uid] = now + (ultimate.Interval or 1)
				ctx.SpawnEffect({ EffectId = "GodspeedSpark", Position = mob.Position, Radius = 2.5 })
				ctx.DealDamage(mob, ultimate.Damage or 0, state.Source)
			end
		end
	end,
	DamageTaken = function(owner, _passive, ctx)
		local speedUntil: number? = ctx.GetSoulState(owner).SpeedUntil
		return if speedUntil and ctx.Now() < speedUntil then 1 - (ultimate.DamageReduction or 0) else 1
	end,
	Skill = function(owner, ability, _tier, ctx, source)
		local origin = ctx.GetPlayerPosition(owner)
		if origin == nil then
			return false
		end
		local target = ctx.FindNearestMob(origin, ability.Range or 0)
		if target == nil then
			return false
		end
		-- Şimşek ilk hedefe elden, sonra hedeften hedefe atlar (çizimi: Util/GodspeedVFX).
		local toward = target.Position - origin
		local flat = Vector3.new(toward.X, 0, toward.Z)
		ctx.SpawnEffect({
			EffectId = "GodspeedCast",
			Position = origin,
			Radius = flat.Magnitude,
			Direction = if flat.Magnitude > 0.1 then flat.Unit else ctx.GetPlayerFacing(owner) or Vector3.zAxis,
			Anchor = owner,
		})
		table.clear(chained)
		local before: Vector3? = nil
		for _ = 1, ability.Targets or 1 do
			if target == nil then
				break
			end
			chained[target] = true
			local position = target.Position
			local hop = if before then Vector3.new(position.X - before.X, 0, position.Z - before.Z) else Vector3.zero
			if before and hop.Magnitude > 0.1 then
				ctx.SpawnEffect({
					EffectId = "GodspeedChain",
					Position = before,
					Radius = 1,
					Direction = hop.Unit,
					Length = hop.Magnitude,
				})
			end
			before = position
			ctx.DealDamage(target, ability.Damage or 0, source)
			Targeting.Nearest(ctx, position, ability.SpreadRange or 0, 1, hits, notChained)
			target = hits[1]
		end
		return true
	end,
	Ultimate = function(owner, ability, _tier, ctx, _source)
		local state = ctx.GetSoulState(owner)
		local duration = ability.Duration or 0
		state.SpeedUntil = ctx.Now() + duration
		state.Shocked = {}
		local origin = ctx.GetPlayerPosition(owner)
		if origin then
			ctx.SpawnEffect({
				EffectId = "GodspeedRush",
				Position = origin,
				Radius = ability.Radius or 0,
				Anchor = owner,
			})
		end
		ctx.BuffPlayer(owner, "soul_godspeed_assassin", BONUSES, duration)
		return true
	end,
})
