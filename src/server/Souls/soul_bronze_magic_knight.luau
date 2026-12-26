--!strict
-- Bronze Magic Knight: hazır küre gelen ilk darbeyi tamamen engeller (Guard: istemcide görünen küre).
local ServerScriptService = game:GetService("ServerScriptService")

local Behaviors = require(ServerScriptService.Server.Core.Behaviors)
local SoulSound = require(ServerScriptService.Server.Core.SoulSound)

return Behaviors.soul({
	Id = "soul_bronze_magic_knight",
	Tick = function(owner, _passive, ctx, _dt)
		local state = ctx.GetSoulState(owner)
		state.Guard = ctx.Now() >= (state.ReadyAt or 0)
	end,
	BlocksHit = function(owner, passive, ctx, _source)
		local state = ctx.GetSoulState(owner)
		if not state.Guard then
			return false
		end
		state.Guard = false
		state.ReadyAt = ctx.Now() + passive.Interval
		SoulSound.Play(owner, "soul_bronze_magic_knight", "Passive", ctx)
		return true
	end,
})
