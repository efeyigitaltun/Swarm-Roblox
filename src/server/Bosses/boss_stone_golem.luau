--!strict
-- ÖRNEK boss davranışı: "slam" yakın alan hasarı, "charge" hedefe doğru atılma.
local ServerScriptService = game:GetService("ServerScriptService")

local Behaviors = require(ServerScriptService.Server.Core.Behaviors)

local CHARGE_HIT_RADIUS = 6

return Behaviors.boss({
	Id = "boss_stone_golem",
	Attacks = {
		slam = function(boss, attack, _target, ctx, source)
			for _, player in ctx.GetPlayers() do
				local pos = ctx.GetPlayerPosition(player)
				if pos and (pos - boss.Position).Magnitude <= attack.Range then
					ctx.DamagePlayer(player, attack.Damage, source)
				end
			end
		end,
		charge = function(boss, attack, target, ctx, source)
			local targetPos = ctx.GetPlayerPosition(target)
			if targetPos == nil then
				return
			end
			local delta = targetPos - boss.Position
			local flat = Vector3.new(delta.X, 0, delta.Z)
			if flat.Magnitude > attack.Range or flat.Magnitude < 1e-3 then
				return
			end
			boss.Position = targetPos - flat.Unit * CHARGE_HIT_RADIUS * 0.5
			for _, player in ctx.GetPlayers() do
				local pos = ctx.GetPlayerPosition(player)
				if pos and (pos - boss.Position).Magnitude <= CHARGE_HIT_RADIUS then
					ctx.DamagePlayer(player, attack.Damage, source)
				end
			end
		end,
	},
})
