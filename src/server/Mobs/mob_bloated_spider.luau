--!strict
-- F1-7 Bloated Spider: kovalar; oyuncuya TriggerRange kadar yaklaşınca durur ve FuseTime saniye uyarı verir
-- (patlama alanı büyüklüğünde "BloatWarning" halkası), sonra alan hasarıyla patlar ve ödülsüz kaybolur.
-- Fitil başladıktan sonra oyuncu uzaklaşsa da patlar (kaçmak için alandan çıkmak gerekir).
local ServerScriptService = game:GetService("ServerScriptService")

local Behaviors = require(ServerScriptService.Server.Core.Behaviors)
local MobSlow = require(ServerScriptService.Server.Core.MobSlow)

local WARNING_EVERY = 0.3 -- uyarı halkası bu aralıkla yenilenir (istemcide efekt 0.35 sn yaşar)

return Behaviors.mob({
	Id = "mob_bloated_spider",
	Tick = function(mob, state, config, ctx, dt)
		local params = config.Params :: { [string]: number }
		local now = ctx.Now()

		if state.ExplodeAt then
			-- Fitil yanıyor: yerinde dur, uyarı halkasını yenile, süre dolunca patla.
			if now >= state.NextWarning then
				state.NextWarning = now + WARNING_EVERY
				ctx.SpawnEffect({ EffectId = "BloatWarning", Position = mob.Position, Radius = params.ExplosionRadius })
			end
			if now >= state.ExplodeAt then
				local source = { Owner = nil, SourceId = mob.TypeId }
				for _, player in ctx.GetPlayers() do
					local pos = ctx.GetPlayerPosition(player)
					if pos then
						local dx, dz = pos.X - mob.Position.X, pos.Z - mob.Position.Z
						if dx * dx + dz * dz <= params.ExplosionRadius * params.ExplosionRadius then
							ctx.DamagePlayer(player, params.ExplosionDamage, source)
						end
					end
				end
				ctx.SpawnEffect({
					EffectId = "BloatExplosion",
					Position = mob.Position,
					Radius = params.ExplosionRadius,
				})
				ctx.DespawnMob(mob)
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
		if distance <= params.TriggerRange then
			state.ExplodeAt = now + params.FuseTime
			state.NextWarning = now
			return
		end
		local remaining = distance - config.HitboxRadius - 1
		if remaining > 1e-3 then
			mob.Position += flat.Unit * math.min(config.MoveSpeed * MobSlow.Factor(mob, ctx.Now()) * dt, remaining)
		end
	end,
})
