--!strict
-- Love Pillar. Q: kılıcını çevresinde savurur, düşman mermilerini de keser. Ulti: hızlanır, aralıklarla kırbaç turu atar.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Behaviors = require(ServerScriptService.Server.Core.Behaviors)
local Targeting = require(ServerScriptService.Server.Core.Targeting)

local HIT_GAP = 0.12 -- sn; savurmaların arası
local config = Config.Souls["soul_love_pillar"]
local skill = config.Skill :: Types.SoulAbility
local ultimate = config.Ultimate :: Types.SoulAbility
local BONUSES: Types.StatBonuses = { AttackSpeed = ultimate.AttackSpeed or 0, MoveSpeed = ultimate.MoveSpeed or 0 }

local hits: { Types.Mob } = {}

local function whip(owner: Player, ctx: Types.Context, ability: Types.SoulAbility)
	local origin = ctx.GetPlayerPosition(owner)
	if origin == nil then
		return
	end
	local range = ability.Range or 0
	ctx.SpawnEffect({ EffectId = "WhipSpin", Position = origin, Radius = range, Anchor = owner })
	for i = 1, Targeting.InCircle(ctx, origin, range, hits) do
		ctx.DealDamage(hits[i], ability.Damage or 0, ctx.GetSoulState(owner).Source)
	end
end

-- İstemciye hareketin başladığını bildirir (Util/LovePillarVFX).
local function announce(owner: Player, effectId: string, ctx: Types.Context, ability: Types.SoulAbility)
	local origin = ctx.GetPlayerPosition(owner)
	if origin then
		ctx.SpawnEffect({
			EffectId = effectId,
			Position = origin,
			Radius = ability.Range or 0,
			Direction = ctx.GetPlayerFacing(owner) or Vector3.zAxis,
			Anchor = owner,
		})
	end
end

return Behaviors.soul({
	Id = "soul_love_pillar",
	Tick = function(owner, _passive, ctx, _dt)
		local state = ctx.GetSoulState(owner)
		local now = ctx.Now()
		if (state.HitsLeft or 0) > 0 then
			local origin = ctx.GetPlayerPosition(owner)
			if origin then
				ctx.CutEnemyProjectiles(origin, skill.Range or 0)
			end
			if now >= state.NextHit then
				state.HitsLeft -= 1
				state.NextHit = now + HIT_GAP
				whip(owner, ctx, skill)
			end
		end
		if state.MarkUntil and now >= state.NextWhip then
			state.NextWhip += ultimate.Interval or 1
			whip(owner, ctx, ultimate)
			if state.NextWhip > state.MarkUntil + 1e-3 then
				state.MarkUntil = nil
			end
		end
	end,
	Skill = function(owner, ability, _tier, ctx, _source)
		local state = ctx.GetSoulState(owner)
		state.HitsLeft = ability.Hits or 1
		state.NextHit = ctx.Now()
		announce(owner, "LoveCast", ctx, ability)
		return true
	end,
	Ultimate = function(owner, ability, _tier, ctx, _source)
		local state = ctx.GetSoulState(owner)
		local duration = ability.Duration or 0
		state.MarkUntil = ctx.Now() + duration
		state.NextWhip = ctx.Now() + (ability.Interval or 1)
		announce(owner, "LoveRush", ctx, ability)
		ctx.BuffPlayer(owner, "soul_love_pillar", BONUSES, duration)
		return true
	end,
})
