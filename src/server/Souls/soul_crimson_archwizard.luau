--!strict
-- Crimson Archwizard. Pasif: Q hazır bekledikçe patlama güçlenir. Q: yavaşlayarak büyü okur, sonra en kalabalık nokta patlar.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Behaviors = require(ServerScriptService.Server.Core.Behaviors)
local SoulSound = require(ServerScriptService.Server.Core.SoulSound)
local Targeting = require(ServerScriptService.Server.Core.Targeting)

local EFFECT_EVERY = 0.3 -- sn; efekt istemcide 0.35 sn yaşar
local LATE = 1 -- sn; okurken düşüp sonra dirilen oyuncunun eski büyüsü patlamaz
local skill = Config.Souls["soul_crimson_archwizard"].Skill :: Types.SoulAbility

local hits: { Types.Mob } = {}

local function explode(owner: Player, ctx: Types.Context, power: number)
	local origin = ctx.GetPlayerPosition(owner)
	if origin == nil then
		return
	end
	local radius = skill.Radius or 0
	local center = Targeting.DensestSpot(ctx, origin, skill.Range or 0, radius) or origin
	ctx.SpawnEffect({ EffectId = "CrimsonExplosion", Position = center, Radius = radius })
	for i = 1, Targeting.InCircle(ctx, center, radius, hits) do
		ctx.DealDamage(hits[i], (skill.Damage or 0) * (1 + power), ctx.GetSoulState(owner).Source)
	end
end

return Behaviors.soul({
	Id = "soul_crimson_archwizard",
	Passive = function(owner, passive, _tier, ctx, dt)
		local state = ctx.GetSoulState(owner)
		if ctx.Now() >= (state.ReadyAt or 0) then
			state.Charge = math.min((state.Charge or 0) + passive.ChargePerSecond * dt, passive.MaxCharge)
		end
	end,
	Tick = function(owner, _passive, ctx, _dt)
		local state = ctx.GetSoulState(owner)
		local now = ctx.Now()
		if state.CastEnd == nil then
			return
		end
		if now >= state.NextEffect then
			state.NextEffect = now + EFFECT_EVERY
			local origin = ctx.GetPlayerPosition(owner)
			if origin then
				ctx.SpawnEffect({ EffectId = "ChantCircle", Position = origin, Radius = 5, Anchor = owner })
			end
		end
		if now >= state.CastEnd then
			local late = now - state.CastEnd > LATE
			state.CastEnd = nil
			if not late then
				explode(owner, ctx, state.CastPower)
				SoulSound.Play(owner, "soul_crimson_archwizard", "Blast", ctx)
			end
		end
	end,
	Skill = function(owner, ability, _tier, ctx, _source)
		local state = ctx.GetSoulState(owner)
		local now = ctx.Now()
		local castTime = ability.CastTime or 0
		state.CastPower = state.Charge or 0
		state.Charge = 0
		state.ReadyAt = now + ability.Cooldown
		state.CastEnd = now + castTime
		state.NextEffect = now
		-- Hızın oranı kadar yavaşlar: hız bonusu olan oyuncu da SelfSlow kadar yavaşlar.
		local speed = 1 + (ctx.GetStats(owner).MoveSpeed or 0)
		ctx.BuffPlayer(owner, "soul_crimson_archwizard", { MoveSpeed = -(ability.SelfSlow or 0) * speed }, castTime)
		return true
	end,
})
