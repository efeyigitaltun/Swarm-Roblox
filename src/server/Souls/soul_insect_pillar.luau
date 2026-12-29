--!strict
-- Insect Pillar. Pasif: vuruşları zehirleyebilir. Q: en yakın düşmanlara saplanır ve kesin zehirler.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Behaviors = require(ServerScriptService.Server.Core.Behaviors)
local Targeting = require(ServerScriptService.Server.Core.Targeting)

local passiveConfig = Config.Souls["soul_insect_pillar"].Passive :: Types.SoulPassive

local STAB_MARGIN = 1 -- stud; saplama görseli hedefin gövdesinden bu kadar geniş

local random = Random.new()
local hits: { Types.Mob } = {}

local function poison(owner: Player, mob: Types.Mob, ctx: Types.Context)
	ctx.BurnMob(mob, {
		Kind = "Poison",
		DamagePerSecond = passiveConfig.PoisonPerSecond,
		Duration = passiveConfig.PoisonDuration,
		Source = ctx.GetSoulState(owner).Source,
		EffectId = "PoisonMark",
	})
end

return Behaviors.soul({
	Id = "soul_insect_pillar",
	OnHit = function(owner, passive, ctx, mob, _source)
		if random:NextNumber() < passive.PoisonChance then
			poison(owner, mob, ctx)
		end
	end,
	Skill = function(owner, ability, _tier, ctx, source)
		local origin = ctx.GetPlayerPosition(owner)
		if origin == nil then
			return false
		end
		local count = Targeting.Nearest(ctx, origin, ability.Range or 0, ability.Targets or 1, hits)
		for i = 1, count do
			local mob = hits[i]
			local toward = Vector3.new(mob.Position.X - origin.X, 0, mob.Position.Z - origin.Z)
			-- Düşman tam üstündeyse yön yoktur; baktığı yöne saplar.
			local way = if toward.Magnitude > 0.1 then toward.Unit else ctx.GetPlayerFacing(owner) or Vector3.zAxis
			if i == 1 then
				ctx.SpawnEffect({
					EffectId = "InsectCast",
					Position = origin,
					Radius = ability.Range or 0,
					Direction = way,
					Anchor = owner,
				})
			end
			ctx.SpawnEffect({
				EffectId = "ButterflyStab",
				Position = mob.Position,
				Radius = Config.Units[mob.TypeId].HitboxRadius + STAB_MARGIN,
				Direction = way,
			})
			poison(owner, mob, ctx)
			ctx.DealDamage(mob, ability.Damage or 0, source)
		end
		return count > 0
	end,
})
