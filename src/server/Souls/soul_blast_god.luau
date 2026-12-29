--!strict
-- Blast God. Pasif: yürüdükçe dolan patlama sıradaki vuruşta patlar. Q: havaya fırlar (havadayken hareket
-- tuşlarıyla hafifçe kayar), indiği yerin çevresini patlatır ve iter.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Behaviors = require(ServerScriptService.Server.Core.Behaviors)
local SoulSound = require(ServerScriptService.Server.Core.SoulSound)
local Targeting = require(ServerScriptService.Server.Core.Targeting)

local MAX_STEP = 6 -- stud; tek tick'te bundan uzun yer değiştirme yürüyüş sayılmaz (atılma, ışınlanma)
local skill = Config.Souls["soul_blast_god"].Skill :: Types.SoulAbility

local hits: { Types.Mob } = {}

local function land(owner: Player, ctx: Types.Context)
	local center = ctx.GetPlayerPosition(owner)
	if center == nil then
		return
	end
	local range, push = skill.Range or 0, skill.Push or 0
	ctx.SpawnEffect({ EffectId = "HowitzerBlast", Position = center, Radius = range })
	SoulSound.Play(owner, "soul_blast_god", "Land", ctx)
	for i = 1, Targeting.InCircle(ctx, center, range, hits) do
		local mob = hits[i]
		local away = Vector3.new(mob.Position.X - center.X, 0, mob.Position.Z - center.Z)
		if away.Magnitude > 1e-3 then
			ctx.PushMob(mob, away.Unit * push)
		end
		ctx.DealDamage(mob, skill.Damage or 0, ctx.GetSoulState(owner).Source)
	end
end

return Behaviors.soul({
	Id = "soul_blast_god",
	OnHit = function(owner, passive, ctx, mob, _source)
		local state = ctx.GetSoulState(owner)
		if (state.Walked or 0) >= passive.WalkDistance then
			state.Walked = 0
			state.Blast = mob.Position
		end
	end,
	Tick = function(owner, passive, ctx, _dt)
		local state = ctx.GetSoulState(owner)
		local position = ctx.GetPlayerPosition(owner)
		if position and state.LastPosition then
			local dx, dz = position.X - state.LastPosition.X, position.Z - state.LastPosition.Z
			local step = math.sqrt(dx * dx + dz * dz)
			if step <= MAX_STEP then
				state.Walked = math.min((state.Walked or 0) + step, passive.WalkDistance)
			end
		end
		state.LastPosition = position
		local blast: Vector3? = state.Blast
		if blast then
			ctx.SpawnEffect({ EffectId = "SweatBlast", Position = blast, Radius = passive.Radius })
			SoulSound.Play(owner, "soul_blast_god", "Passive", ctx)
			for i = 1, Targeting.InCircle(ctx, blast, passive.Radius, hits) do
				ctx.DealDamage(hits[i], passive.Damage, state.Source)
			end
			state.Blast = nil -- patlamanın kendi vuruşları yeni patlama başlatmaz
		end
		if state.LandAt and ctx.Now() >= state.LandAt then
			state.LandAt = nil
			land(owner, ctx)
		end
	end,
	Skill = function(owner, ability, _tier, ctx, _source)
		local castTime = ability.CastTime or 0
		local position = ctx.GetPlayerPosition(owner)
		if position then
			ctx.SpawnEffect({ EffectId = "BlastGodLeap", Position = position, Radius = 1, Anchor = owner })
		end
		ctx.DashPlayer(owner, Vector3.zero, 0, castTime, ability.LeapHeight, ability.AirSpeed)
		ctx.ProtectPlayer(owner, castTime + (ability.Protection or 0)) -- havadayken ve inince kısa süre hasar almaz (Ekin)
		ctx.GetSoulState(owner).LandAt = ctx.Now() + castTime
		return true
	end,
})
