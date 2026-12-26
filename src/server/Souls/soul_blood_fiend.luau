--!strict
-- Blood Fiend: yeterince öldürünce yakındaki düşmana kan çekici iner; menzilde düşman yoksa bekler.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Types = require(ReplicatedStorage.Shared.Types)
local Behaviors = require(ServerScriptService.Server.Core.Behaviors)
local SoulSound = require(ServerScriptService.Server.Core.SoulSound)

local hits: { Types.Mob } = {}

return Behaviors.soul({
	Id = "soul_blood_fiend",
	OnKill = function(owner, _passive, ctx, _mob)
		local state = ctx.GetSoulState(owner)
		state.Kills = (state.Kills or 0) + 1
	end,
	Tick = function(owner, passive, ctx, _dt)
		local state = ctx.GetSoulState(owner)
		if (state.Kills or 0) < passive.Kills then
			return
		end
		local origin = ctx.GetPlayerPosition(owner)
		local target = origin and ctx.FindNearestMob(origin, passive.Range)
		if target == nil then
			return
		end
		state.Kills -= passive.Kills
		local center = target.Position
		ctx.SpawnEffect({ EffectId = "BloodHammer", Position = center, Radius = passive.Radius })
		SoulSound.Play(owner, "soul_blood_fiend", "Passive", ctx)
		local count = ctx.FindMobsInRadius(center, passive.Radius, hits)
		for i = 1, count do
			ctx.DealDamage(hits[i], passive.Damage, state.Source)
		end
		ctx.HealPlayer(owner, passive.Heal)
	end,
})
