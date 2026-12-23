--!strict
-- The Black Swordsman. Pasif: canı azaldıkça saldırı hızı artar. Q: önündeki yarım daireyi biçer ve iter.
-- Ulti: daha çok vurur ve ölmez; bitince can kaybeder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Behaviors = require(ServerScriptService.Server.Core.Behaviors)
local Targeting = require(ServerScriptService.Server.Core.Targeting)

local BUFF_TIME = 1 -- sn; pasif yarım saniyede bir yeniler
local STEPS = 10 -- saldırı hızı bu kadar kademede artar (her can değişiminde stat yeniden hesaplanmasın)
local EFFECT_EVERY = 0.3 -- sn; efekt istemcide 0.35 sn yaşar
local config = Config.Souls["soul_black_swordsman"]
local passiveConfig = config.Passive :: Types.SoulPassive
local ultimate = config.Ultimate :: Types.SoulAbility
local RAGE: { Types.StatBonuses } = {}
for i = 1, STEPS do
	RAGE[i] = { AttackSpeed = passiveConfig.MaxAttackSpeed * i / STEPS }
end
local BERSERK: Types.StatBonuses = { Damage = ultimate.DamageBonus or 0 }

local hits: { Types.Mob } = {}

return Behaviors.soul({
	Id = "soul_black_swordsman",
	Passive = function(owner, _passive, _tier, ctx, _dt)
		local missing = 1 - math.clamp(ctx.GetHealthRatio(owner), 0, 1)
		local step = math.floor(missing * STEPS + 0.5)
		if step > 0 then
			ctx.BuffPlayer(owner, "soul_black_swordsman", RAGE[step], BUFF_TIME)
		end
	end,
	SurvivesLethal = function(owner, _passive, ctx)
		return if ctx.GetSoulState(owner).BerserkUntil then 0 else nil
	end,
	Tick = function(owner, _passive, ctx, _dt)
		local state = ctx.GetSoulState(owner)
		if state.BerserkUntil == nil then
			return
		end
		local now = ctx.Now()
		if now >= state.BerserkUntil then
			state.BerserkUntil = nil
			ctx.DrainHealth(owner, ultimate.HealthCost or 0)
		elseif now >= state.BerserkEffect then
			state.BerserkEffect = now + EFFECT_EVERY
			local origin = ctx.GetPlayerPosition(owner)
			if origin then
				ctx.SpawnEffect({ EffectId = "BerserkAura", Position = origin, Radius = 4, Anchor = owner })
			end
		end
	end,
	Skill = function(owner, ability, _tier, ctx, source)
		local origin = ctx.GetPlayerPosition(owner)
		if origin == nil then
			return false
		end
		local facing = ctx.GetPlayerFacing(owner) or Vector3.zAxis
		local range = ability.Range or 0
		ctx.SpawnEffect({ EffectId = "GreatCleave", Position = origin + facing * (range / 2), Radius = range / 2 })
		for i = 1, Targeting.InArc(ctx, origin, facing, range, ability.Angle or 360, hits) do
			local mob = hits[i]
			local away = Vector3.new(mob.Position.X - origin.X, 0, mob.Position.Z - origin.Z)
			if away.Magnitude > 1e-3 then
				ctx.PushMob(mob, away.Unit * (ability.Push or 0))
			end
			ctx.DealDamage(mob, ability.Damage or 0, source)
		end
		return true
	end,
	Ultimate = function(owner, ability, _tier, ctx, _source)
		local state = ctx.GetSoulState(owner)
		local duration = ability.Duration or 0
		state.BerserkUntil = ctx.Now() + duration
		state.BerserkEffect = ctx.Now()
		ctx.BuffPlayer(owner, "soul_black_swordsman" .. ":berserk", BERSERK, duration)
		return true
	end,
})
