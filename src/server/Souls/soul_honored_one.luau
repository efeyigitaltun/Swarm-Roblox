--!strict
-- The Honored One. Pasif: yakınındaki düşmanlar yavaşlar, aralıklarla bir darbe ona ulaşmaz. Q: Mavi ilerideki
-- noktaya çeker; Q'ya yeniden basınca Kırmızı uçar, ilk düşmanda ya da yolunun sonunda patlar. Ulti: sahne bitince çevresindeki düşmanlar donar ve daha çok hasar alır.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Behaviors = require(ServerScriptService.Server.Core.Behaviors)
local SoulShot = require(ServerScriptService.Server.Core.SoulShot)
local Targeting = require(ServerScriptService.Server.Core.Targeting)

local SLOW_TIME = 0.8 -- sn; pasif yarım saniyede bir yeniler, uzaklaşan düşmanda bu sürede kalkar
local PULL_STOP = 1.5 -- stud; noktaya bu kadar yaklaşan düşman daha çekilmez
local EFFECT_EVERY = 0.3 -- sn; efekt istemcide 0.35 sn yaşar
local config = Config.Souls["soul_honored_one"]
local skill = config.Skill :: Types.SoulAbility
local ultimate = config.Ultimate :: Types.SoulAbility

local hits: { Types.Mob } = {}

local function pull(point: Vector3, ctx: Types.Context, dt: number)
	for i = 1, Targeting.InCircle(ctx, point, skill.SpreadRange or 0, hits) do
		local mob = hits[i]
		local toward = Vector3.new(point.X - mob.Position.X, 0, point.Z - mob.Position.Z)
		local left = toward.Magnitude - PULL_STOP
		if left > 0 then
			ctx.PushMob(mob, toward.Unit * math.min((skill.Pull or 0) * dt, left))
		end
	end
end

local function explode(point: Vector3, ctx: Types.Context, source: Types.DamageSource)
	local radius = skill.Radius or 0
	ctx.SpawnEffect({ EffectId = "RedBurst", Position = point, Radius = radius })
	for i = 1, Targeting.InCircle(ctx, point, radius, hits) do
		local mob = hits[i]
		local away = Vector3.new(mob.Position.X - point.X, 0, mob.Position.Z - point.Z)
		if away.Magnitude > 1e-3 then
			ctx.PushMob(mob, away.Unit * (skill.Push or 0))
		end
		ctx.DealDamage(mob, skill.Damage or 0, source)
	end
end

local function openVoid(owner: Player, ctx: Types.Context)
	local origin = ctx.GetPlayerPosition(owner)
	if origin == nil then
		return
	end
	local range, duration = ultimate.Range or 0, ultimate.Duration or 0
	ctx.SpawnEffect({ EffectId = "EndlessVoid", Position = origin, Radius = range })
	for i = 1, Targeting.InCircle(ctx, origin, range, hits) do
		local mob = hits[i]
		local weaken = if Config.Bosses[mob.TypeId] then ultimate.BossWeaken else ultimate.Weaken
		ctx.FreezeMob(mob, duration, ultimate.BossFreezeTime)
		ctx.WeakenMob(mob, weaken or 0, duration)
	end
end

return Behaviors.soul({
	Id = "soul_honored_one",
	Passive = function(owner, passive, _tier, ctx, _dt)
		local origin = ctx.GetPlayerPosition(owner)
		if origin then
			for i = 1, ctx.FindMobsInRadius(origin, passive.Range, hits) do
				ctx.SlowMob(hits[i], 1 - passive.Slow, SLOW_TIME)
			end
		end
	end,
	BlocksHit = function(owner, passive, ctx, _source)
		local state = ctx.GetSoulState(owner)
		if ctx.Now() < (state.ReadyAt or 0) then
			return false
		end
		state.ReadyAt = ctx.Now() + passive.Interval
		return true
	end,
	Tick = function(owner, _passive, ctx, dt)
		local state = ctx.GetSoulState(owner)
		local now = ctx.Now()
		local point: Vector3? = state.BluePoint
		if point then
			if now >= state.BlueUntil then
				state.BluePoint = nil
			else
				if now >= state.BlueEffect then
					state.BlueEffect = now + EFFECT_EVERY
					ctx.SpawnEffect({ EffectId = "BlueVoid", Position = point, Radius = 5 })
				end
				pull(point, ctx, dt)
			end
		end
		local redPoint: Vector3? = state.RedPoint
		if redPoint and now >= state.RedAt then
			state.RedPoint = nil
			explode(redPoint, ctx, state.Source)
		end
		if state.VoidAt and now >= state.VoidAt then
			state.VoidAt = nil
			openVoid(owner, ctx)
		end
	end,
	-- İlk basış Mavi, Mavi sürerken ikinci basış Kırmızı.
	Skill = function(owner, ability, _tier, ctx, source)
		local state = ctx.GetSoulState(owner)
		local now = ctx.Now()
		if now < (state.RecastUntil or 0) then
			local target, flightTime = SoulShot(owner, ability, ctx, source, "RedOrb", function(mob)
				state.RedPoint = nil
				state.BluePoint = nil
				explode(mob.Position, ctx, source)
			end)
			if target == nil then
				return false
			end
			state.RecastUntil = nil
			state.RedPoint = target
			state.RedAt = now + flightTime
			-- Mavi, Kırmızı varana kadar düşmanları tutar.
			state.BlueUntil = math.max(state.BlueUntil, state.RedAt)
			return true
		end
		local origin = ctx.GetPlayerPosition(owner)
		if origin == nil then
			return false
		end
		local facing = ctx.GetPlayerFacing(owner) or Vector3.zAxis
		local point = origin + facing * (ability.BlueRange or 0)
		if Targeting.InCircle(ctx, point, ability.SpreadRange or 0, hits) == 0 then
			return false
		end
		state.BluePoint = point
		state.BlueEffect = now
		state.BlueUntil = now + (ability.Duration or 0)
		state.RecastUntil = state.BlueUntil
		return true
	end,
	Ultimate = function(owner, ability, _tier, ctx, _source)
		ctx.GetSoulState(owner).VoidAt = ctx.Now() + (ability.SceneTime or 0)
		return true
	end,
})
