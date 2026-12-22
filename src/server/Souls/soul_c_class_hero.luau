--!strict
-- C-Class Hero: run'da bir kez öldürecek darbeden sağ çıkar.
local ServerScriptService = game:GetService("ServerScriptService")

local Behaviors = require(ServerScriptService.Server.Core.Behaviors)

return Behaviors.soul({
	Id = "soul_c_class_hero",
	SurvivesLethal = function(owner, passive, ctx)
		local state = ctx.GetSoulState(owner)
		if state.Survived then
			return nil
		end
		state.Survived = true
		return passive.Protection
	end,
})
