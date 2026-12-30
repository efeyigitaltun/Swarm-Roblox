--!strict
-- Pirate Hunter. Pasif: kritikleri güçlü. Q: kısa bir duruştan (CastTime) sonra atılır, yolundaki düşmanlar donar; FreezeTime
-- sonra hepsi aynı anda kesilir (Ekin: önce atılma, ardından kesik). Boss donmaz ama aynı anda kesilir. Ulti: önünde açılan kılıç hortumu düşmanları içine çeker (boss çekilmez).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Behaviors = require(ServerScriptService.Server.Core.Behaviors)
local DashStrike = require(ServerScriptService.Server.Core.DashStrike)
local SoulZones = require(ServerScriptService.Server.Core.SoulZones)
local Targeting = require(ServerScriptService.Server.Core.Targeting)

local CUT_RADIUS = 3 -- stud; kesik efektinin yarıçapı (düşman başına)
local PULL_STOP = 2 -- stud; merkeze bu kadar yaklaşan düşman daha çekilmez
local LATE = 1 -- sn; dururken düşüp sonra dirilen oyuncu atılmaz
local skill = Config.Souls["soul_pirate_hunter"].Skill :: Types.SoulAbility
local ultimate = Config.Souls["soul_pirate_hunter"].Ultimate :: Types.SoulAbility

type Cut = { Mob: Types.Mob, Uid: number } -- mob tabloları havuzdan gelir: Uid değiştiyse artık başka bir mob

local hits: { Types.Mob } = {}

local function dash(owner: Player, ctx: Types.Context, state: { [string]: any })
	local freeze = skill.FreezeTime or 0
	local cuts: { Cut } = {}
	local from, to, dashTime = DashStrike(owner, skill, ctx, state.Source, nil, nil, function(mob, time)
		ctx.FreezeMob(mob, time + freeze)
		table.insert(cuts, { Mob = mob, Uid = mob.Uid })
	end)
	if from == nil or to == nil then
		return
	end
	local path = to - from
	ctx.SpawnEffect({
		EffectId = "PirateDash",
		Position = from,
		Radius = path.Magnitude,
		Direction = if path.Magnitude > 0.1 then path.Unit else ctx.GetPlayerFacing(owner) or Vector3.zAxis,
		Anchor = owner,
	})
	state.Cuts = cuts
	state.CutAt = ctx.Now() + dashTime + freeze
end

return Behaviors.soul({
	Id = "soul_pirate_hunter",
	CritDealt = function(_owner, passive, _ctx)
		return 1 + passive.CritBonus
	end,
	Tick = function(owner, _passive, ctx, dt)
		local state = ctx.GetSoulState(owner)
		if state.DashAt and ctx.Now() >= state.DashAt then
			local late = ctx.Now() - state.DashAt > LATE
			state.DashAt = nil
			if not late then
				dash(owner, ctx, state)
			end
		end
		if state.Cuts and ctx.Now() >= state.CutAt then
			local cuts: { Cut } = state.Cuts
			state.Cuts = nil
			for _, cut in cuts do
				if cut.Mob.Alive and cut.Mob.Uid == cut.Uid then
					ctx.SpawnEffect({ EffectId = "TripleSlash", Position = cut.Mob.Position, Radius = CUT_RADIUS })
					ctx.DealDamage(cut.Mob, skill.Damage or 0, state.Source)
				end
			end
		end
		local center: Vector3? = state.Tornado
		if center and ctx.Now() < state.TornadoUntil then
			for i = 1, Targeting.InCircle(ctx, center, ultimate.Radius or 0, hits) do
				local mob = hits[i]
				local toward = Vector3.new(center.X - mob.Position.X, 0, center.Z - mob.Position.Z)
				local left = toward.Magnitude - PULL_STOP
				if left > 0 then
					ctx.PushMob(mob, toward.Unit * math.min((ultimate.Pull or 0) * dt, left))
				end
			end
		end
		SoulZones.Step(state, ctx)
	end,
	Skill = function(owner, ability, _tier, ctx, _source)
		local origin = ctx.GetPlayerPosition(owner)
		if origin == nil then
			return false
		end
		local state = ctx.GetSoulState(owner)
		local castTime = ability.CastTime or 0
		state.DashAt = ctx.Now() + castTime
		ctx.DashPlayer(owner, Vector3.zAxis, 0, castTime) -- duruş bitene kadar yerinde kalır
		ctx.SpawnEffect({
			EffectId = "PirateCharge",
			Position = origin,
			Radius = 5,
			Direction = ctx.GetPlayerFacing(owner) or Vector3.zAxis,
			Anchor = owner,
		})
		return true
	end,
	Ultimate = function(owner, ability, _tier, ctx, _source)
		local origin = ctx.GetPlayerPosition(owner)
		if origin == nil then
			return false
		end
		local facing = ctx.GetPlayerFacing(owner) or Vector3.zAxis
		local center = origin + facing * (ability.Range or 0)
		ctx.SpawnEffect({
			EffectId = "PirateSpin",
			Position = origin,
			Radius = ability.Range or 0,
			Direction = facing,
			Anchor = owner,
		})
		local state = ctx.GetSoulState(owner)
		local now = ctx.Now()
		state.Tornado = center
		state.TornadoUntil = now + (ability.Duration or 0)
		SoulZones.Add(state, {
			From = center,
			To = center,
			Radius = ability.Radius or 0,
			DamagePerSecond = ability.DamagePerSecond or 0,
			Until = state.TornadoUntil,
			EffectId = "SwordTornado",
			Rings = 1,
		}, now)
		return true
	end,
})
