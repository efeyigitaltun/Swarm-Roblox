--!strict
-- 2. harita, tüylü yumrukçu: en yakın oyuncuyu kovalar. TriggerRange'e girince durur, PunchWindup saniye kurulur ve
-- vurur; yumruk değdiği anda hedef PunchReach'ten uzaktaysa ıskalar. İki yumruk arası PunchInterval saniyedir ve
-- oyuncu menzilden çıkıp geri gelse de kısalmaz. Sayılar Config'teki Params'ta.
local ServerScriptService = game:GetService("ServerScriptService")

local Behaviors = require(ServerScriptService.Server.Core.Behaviors)
local MobSlow = require(ServerScriptService.Server.Core.MobSlow)

return Behaviors.mob({
	Id = "mob_hairy_brawler",
	Tick = function(mob, state, config, ctx, dt)
		local params = config.Params :: { [string]: number }
		local now = ctx.Now()

		if state.HitAt then
			-- Yumruk yolda: yerinde dur, vakti gelince hedef hâlâ yakındaysa vur.
			if now >= state.HitAt then
				local victim: Player = state.Victim
				state.HitAt, state.Victim = nil, nil
				local pos = ctx.GetPlayerPosition(victim)
				if pos then
					local dx, dz = pos.X - mob.Position.X, pos.Z - mob.Position.Z
					if dx * dx + dz * dz <= params.PunchReach * params.PunchReach then
						ctx.DamagePlayer(victim, params.PunchDamage, { Owner = nil, SourceId = mob.TypeId })
					end
				end
			end
			return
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
		if distance > params.TriggerRange then
			-- Menzilin az içine kadar yürür; tam sınırda durup titremesin.
			local step = config.MoveSpeed * MobSlow.Factor(mob, now) * dt
			mob.Position += flat.Unit * math.min(step, distance - params.TriggerRange * 0.9)
			return
		end

		if now >= (state.NextPunch or 0) then
			-- Tick aralığı birikip ritmi kaydırmasın: istemcideki animasyon aynı aralıkla döner.
			state.NextPunch = math.max(state.NextPunch or 0, now - dt) + params.PunchInterval
			state.HitAt = now + params.PunchWindup
			state.Victim = targetPlayer
		end
	end,
})
