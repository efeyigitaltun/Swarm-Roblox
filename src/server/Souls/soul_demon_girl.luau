--!strict
-- Demon Girl: ona vuran düşman yanar.
local ServerScriptService = game:GetService("ServerScriptService")

local Behaviors = require(ServerScriptService.Server.Core.Behaviors)
local SoulSound = require(ServerScriptService.Server.Core.SoulSound)

return Behaviors.soul({
	Id = "soul_demon_girl",
	OnHurt = function(owner, passive, ctx, attacker)
		if attacker then
			ctx.BurnMob(attacker, {
				Kind = "DemonFire",
				DamagePerSecond = passive.BurnPerSecond,
				Duration = passive.BurnDuration,
				Source = ctx.GetSoulState(owner).Source,
				EffectId = "DemonFire",
			})
			SoulSound.Play(owner, "soul_demon_girl", "Passive", ctx)
		end
	end,
})
