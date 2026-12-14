--!strict
-- ÖRNEK mob davranışı: kovalar, belirli aralıkla hedefe doğru kısa süre hızlanır.
-- Denge değerleri Config'teki Params'tan okunur (src/shared/Config/Mobs/mob_dasher.luau).
local ServerScriptService = game:GetService("ServerScriptService")

local Behaviors = require(ServerScriptService.Server.Core.Behaviors)
local MobSlow = require(ServerScriptService.Server.Core.MobSlow)

return Behaviors.mob({
	Id = "mob_dasher",
	Tick = function(mob, state, config, ctx, dt)
		local params = config.Params :: { [string]: number }
		local now = ctx.Now()
		if state.NextDash == nil then
			state.NextDash = now + params.DashInterval
			state.DashUntil = 0
		end
		if now >= state.NextDash then
			state.DashUntil = now + params.DashDuration
			state.NextDash = now + params.DashInterval
		end

		local targetPlayer = nil
		local targetPos: Vector3? = nil
		local best = math.huge
		for _, player in ctx.GetPlayers() do
			local pos = ctx.GetPlayerPosition(player)
			if pos then
				local d = (pos - mob.Position).Magnitude
				if d < best then
					best, targetPlayer, targetPos = d, player, pos
				end
			end
		end
		if targetPos == nil or targetPlayer == nil then
			return
		end
		mob.TargetUserId = targetPlayer.UserId

		local speed = config.MoveSpeed * MobSlow.Factor(mob, now)
		if now < state.DashUntil then
			speed *= params.DashMultiplier
		end
		local delta = targetPos - mob.Position
		local flat = Vector3.new(delta.X, 0, delta.Z)
		-- Oyuncunun içine girmesin: Hitbox kenarı oyuncuya (~1 stud yarıçap) değince dur.
		local remaining = flat.Magnitude - config.HitboxRadius - 1
		if remaining > 1e-3 then
			local step = math.min(speed * dt, remaining)
			mob.Position += flat.Unit * step
		end
	end,
})
