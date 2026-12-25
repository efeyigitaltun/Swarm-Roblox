--!strict
-- Greatest Psychic: yakındaki düşmanları yavaşlatır; hazırken düşman yoksa bekler.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Types = require(ReplicatedStorage.Shared.Types)
local Behaviors = require(ServerScriptService.Server.Core.Behaviors)
local SoulSound = require(ServerScriptService.Server.Core.SoulSound)

local hits: { Types.Mob } = {}

return Behaviors.soul({
	Id = "soul_greatest_psychic",
	Passive = function(owner, passive, _tier, ctx, _dt)
		local state = ctx.GetSoulState(owner)
		local origin = ctx.GetPlayerPosition(owner)
		if origin == nil or ctx.Now() < (state.NextAt or 0) then
			return
		end
		local count = ctx.FindMobsInRadius(origin, passive.Range, hits)
		if count == 0 then
			return
		end
		state.NextAt = ctx.Now() + passive.Interval
		ctx.SpawnEffect({ EffectId = "SaltSplash", Position = origin, Radius = passive.Range })
		SoulSound.Play(owner, "soul_greatest_psychic", "Passive", ctx)
		for i = 1, count do
			ctx.SlowMob(hits[i], 1 - passive.Slow, passive.Duration)
		end
	end,
})
