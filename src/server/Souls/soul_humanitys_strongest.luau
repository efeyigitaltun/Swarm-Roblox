--!strict
-- Humanity's Strongest. Q: menzildeki en güçlü düşmana uçar ve art arda keser; bu sırada hasar almaz.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Behaviors = require(ServerScriptService.Server.Core.Behaviors)
local Targeting = require(ServerScriptService.Server.Core.Targeting)

local FLIGHT_TIME = 0.25 -- sn
local HIT_GAP = 0.1 -- sn
local REACH = 12 -- stud; hedef ölürse kalan kesikler bu yakınlıktaki en güçlü düşmana gider
local skill = Config.Souls["soul_humanitys_strongest"].Skill :: Types.SoulAbility

return Behaviors.soul({
	Id = "soul_humanitys_strongest",
	Tick = function(owner, _passive, ctx, _dt)
		local state = ctx.GetSoulState(owner)
		if (state.HitsLeft or 0) <= 0 or ctx.Now() < state.NextHit then
			return
		end
		state.HitsLeft -= 1
		state.NextHit = ctx.Now() + HIT_GAP
		local target: Types.Mob? = state.Target
		if target == nil or not target.Alive or target.Uid ~= state.TargetUid then
			target = Targeting.Strongest(ctx, state.Landing, REACH)
			state.Target = target
			state.TargetUid = target and target.Uid
		end
		if target then
			ctx.SpawnEffect({ EffectId = "SpinSlash", Position = target.Position, Radius = 4 })
			ctx.DealDamage(target, skill.Damage or 0, state.Source)
		end
	end,
	Skill = function(owner, ability, _tier, ctx, _source)
		local origin = ctx.GetPlayerPosition(owner)
		local target = origin and Targeting.Strongest(ctx, origin, ability.Range or 0)
		if origin == nil or target == nil then
			return false
		end
		local hitCount = ability.Hits or 1
		local toward = Vector3.new(target.Position.X - origin.X, 0, target.Position.Z - origin.Z)
		-- Hedefin gövdesinin hemen önünde durur.
		local distance = math.max(toward.Magnitude - Config.Units[target.TypeId].HitboxRadius - 2, 0)
		ctx.ProtectPlayer(owner, FLIGHT_TIME + HIT_GAP * hitCount)
		local state = ctx.GetSoulState(owner)
		state.Landing = ctx.DashPlayer(owner, toward, distance, FLIGHT_TIME)
		state.Target, state.TargetUid = target, target.Uid
		state.HitsLeft = hitCount
		state.NextHit = ctx.Now() + FLIGHT_TIME
		return true
	end,
})
