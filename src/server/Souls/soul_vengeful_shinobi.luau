--!strict
-- Vengeful Shinobi. Pasif: hasar alınca çevresini çarpar ve dondurur. Q: şimşekle atılır, vardığı yer patlar;
-- bossa daha çok vurur. Ulti: baktığı yöne giden, değdiği herkesi delen dev ok.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Behaviors = require(ServerScriptService.Server.Core.Behaviors)
local DashStrike = require(ServerScriptService.Server.Core.DashStrike)
local Targeting = require(ServerScriptService.Server.Core.Targeting)

local BLAST_DELAY = 0.15 -- sn; atılmanın süresi (DashStrike)
local skill = Config.Souls["soul_vengeful_shinobi"].Skill :: Types.SoulAbility

local hits: { Types.Mob } = {}

local function bossMultiplier(mob: Types.Mob): number
	return if Config.Bosses[mob.TypeId] then 1 + (skill.BossDamage or 0) else 1
end

local function blast(point: Vector3, ctx: Types.Context, source: Types.DamageSource)
	local radius = skill.BlastRadius or 0
	ctx.SpawnEffect({ EffectId = "LightningBurst", Position = point, Radius = radius })
	for i = 1, Targeting.InCircle(ctx, point, radius, hits) do
		ctx.DealDamage(hits[i], (skill.BlastDamage or 0) * bossMultiplier(hits[i]), source)
	end
end

return Behaviors.soul({
	Id = "soul_vengeful_shinobi",
	OnHurt = function(owner, _passive, ctx, _attacker)
		ctx.GetSoulState(owner).Hurt = true
	end,
	Tick = function(owner, passive, ctx, _dt)
		local state = ctx.GetSoulState(owner)
		local point: Vector3? = state.BlastPoint
		if point and ctx.Now() >= state.BlastAt then
			state.BlastPoint = nil
			blast(point, ctx, state.Source)
		end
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
		local _, target = DashStrike(owner, ability, ctx, source, "LightningDash", bossMultiplier)
		if target == nil then
			return false
		end
		local state = ctx.GetSoulState(owner)
		state.BlastPoint = target
		state.BlastAt = ctx.Now() + BLAST_DELAY
		return true
	end,
	Ultimate = function(owner, ability, _tier, ctx, source)
		local origin = ctx.GetPlayerPosition(owner)
		if origin == nil then
			return false
		end
		ctx.SpawnProjectile({
			Origin = origin,
			Direction = ctx.GetPlayerFacing(owner) or Vector3.zAxis,
			Speed = ability.ProjectileSpeed or 0,
			Range = ability.Range or 0,
			Pierce = math.huge,
			Damage = ability.Damage or 0,
			-- Motor mermileri Area statıyla büyütür; Soul yeteneklerinin alanı sabittir.
			HitRadius = (ability.Width or 0) / 2 / (1 + (ctx.GetStats(owner).Area or 0)),
			VisualId = "GiantArrow",
		}, source)
		return true
	end,
})
