--!strict
-- F1-7 Cannon Demon: en yakın oyuncuya FireRange mesafesinde kalmaya çalışır (Core/RangedMovement), FireInterval
-- saniyede bir ona bir top atar (EnemyProjectiles). Sayılar Config'teki Params'ta.
local ServerScriptService = game:GetService("ServerScriptService")

local Behaviors = require(ServerScriptService.Server.Core.Behaviors)
local RangedMovement = require(ServerScriptService.Server.Core.RangedMovement)
local MobSlow = require(ServerScriptService.Server.Core.MobSlow)

return Behaviors.mob({
	Id = "mob_cannon_demon",
	Tick = function(mob, state, config, ctx, dt)
		local params = config.Params :: { [string]: number }
		local now = ctx.Now()
		if state.NextShot == nil then
			-- Doğar doğmaz ateş etmesin: ilk atış biraz gecikmeli ve moblar arasında dağınık.
			state.NextShot = now + params.FireInterval * (0.5 + (mob.Uid % 7) / 14)
		end

		local targetPlayer, targetPos, best = nil, nil, math.huge
		for _, player in ctx.GetPlayers() do
			local pos = ctx.GetPlayerPosition(player)
			if pos then
				local d = (pos - mob.Position).Magnitude
				if d < best then
					best, targetPlayer, targetPos = d, player, pos
				end
			end
		end
		if targetPlayer == nil or targetPos == nil then
			return
		end
		mob.TargetUserId = targetPlayer.UserId

		local delta = targetPos - mob.Position
		local flat = Vector3.new(delta.X, 0, delta.Z)
		local distance = flat.Magnitude
		if distance < 1e-3 then
			return
		end
		local dir = flat / distance
		RangedMovement.Step(mob, dir, distance, params.FireRange, config.MoveSpeed * MobSlow.Factor(mob, now), dt)

		if now >= state.NextShot and distance <= params.FireRange then
			state.NextShot = now + params.FireInterval
			ctx.SpawnEnemyProjectile({
				Origin = Vector3.new(mob.Position.X, targetPos.Y, mob.Position.Z), -- oyuncu mermileri gibi kök yüksekliğinde
				Direction = dir,
				Speed = params.BallSpeed,
				Range = params.BallRange,
				Damage = params.BallDamage,
				HitRadius = params.BallRadius,
				VisualId = "CannonBall",
			}, { Owner = nil, SourceId = mob.TypeId, Mob = mob, MobUid = mob.Uid })
		end
	end,
})
