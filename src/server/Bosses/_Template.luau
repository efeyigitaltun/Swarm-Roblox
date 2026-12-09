--!strict
-- ŞABLON: boss davranışı. Kopyalayın, adını boss'un ID'si yapın (boss_xxx.luau).
-- Config'teki her saldırı ID'si için bir fonksiyon yazın. Faz geçişini ve Telegraph beklemesini motor yapar.
local ServerScriptService = game:GetService("ServerScriptService")

local Behaviors = require(ServerScriptService.Server.Core.Behaviors)

return Behaviors.boss({
	Id = "boss_template",
	Attacks = {
		slam = function(boss, attack, _target, ctx, source)
			for _, player in ctx.GetPlayers() do
				local pos = ctx.GetPlayerPosition(player)
				if pos and (pos - boss.Position).Magnitude <= attack.Range then
					ctx.DamagePlayer(player, attack.Damage, source)
				end
			end
		end,
	},
})
