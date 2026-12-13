--!strict
-- F2-1 Upper Moon Warrior davranışı: sadece hasar anı. Uyarı, yön kilidi, kombo tekrarı ve atılma
-- hareketi motorda (Swarm/BossRunner); yön boss.State.AimDir'de.
local ServerScriptService = game:GetService("ServerScriptService")

local Behaviors = require(ServerScriptService.Server.Core.Behaviors)

local PLAYER_RADIUS = 1.5 -- oyuncu gövdesi: kenarı alana değen oyuncu da vurulur
local FIST_SPREAD = math.rad(8) -- yumruk mermisinin hedeften en fazla sapması
local FIST_RADIUS = 1.2 -- yumruk mermisinin yarıçapı (stud)
local FIST_VISUAL = "CannonBall" -- Kişi 3 yumruk görselini yapana kadar

local function flatOffset(from: Vector3, to: Vector3): (number, number, number)
	local dx, dz = to.X - from.X, to.Z - from.Z
	return dx, dz, math.sqrt(dx * dx + dz * dz)
end

return Behaviors.boss({
	Id = "boss_upper_moon_warrior",
	Attacks = {
		shockwave = function(boss, attack, _target, ctx, source)
			for _, player in ctx.GetPlayers() do
				local pos = ctx.GetPlayerPosition(player)
				if pos then
					local _, _, d = flatOffset(boss.Position, pos)
					if d <= attack.Range + PLAYER_RADIUS then
						ctx.DamagePlayer(player, attack.Damage, source)
					end
				end
			end
		end,
		combo = function(boss, attack, _target, ctx, source)
			local aim: Vector3 = boss.State.AimDir
			local halfAngle = math.rad((attack.Angle or 90) / 2)
			local minDot = math.cos(halfAngle)
			for _, player in ctx.GetPlayers() do
				local pos = ctx.GetPlayerPosition(player)
				if pos then
					local dx, dz, d = flatOffset(boss.Position, pos)
					if d <= attack.Range + PLAYER_RADIUS then
						-- Boss'un dibindeki oyuncu (gövdenin içinde) yönden bağımsız vurulur.
						if d < 1e-3 or (dx * aim.X + dz * aim.Z) / d >= minDot or d <= PLAYER_RADIUS * 2 then
							ctx.DamagePlayer(player, attack.Damage, source)
						end
					end
				end
			end
		end,
		-- İniş anı: boss iniş noktasında; Width yarıçaplı halkadaki herkes vurulur.
		leap_slam = function(boss, attack, _target, ctx, source)
			local radius = (attack.Width or attack.Range) + PLAYER_RADIUS
			for _, player in ctx.GetPlayers() do
				local pos = ctx.GetPlayerPosition(player)
				if pos then
					local _, _, d = flatOffset(boss.Position, pos)
					if d <= radius then
						ctx.DamagePlayer(player, attack.Damage, source)
					end
				end
			end
		end,
		-- Her yumruk: hedefin o anki yerine (küçük sapmayla) bir mermi.
		fist_barrage = function(boss, attack, target, ctx, source)
			local pos = ctx.GetPlayerPosition(target)
			if pos == nil then
				return
			end
			local dx, dz, d = flatOffset(boss.Position, pos)
			if d < 1e-3 then
				dx, dz, d = 0, 1, 1
			end
			local angle = math.atan2(dz, dx) + (math.random() * 2 - 1) * FIST_SPREAD
			local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
			boss.State.AimDir = dir
			ctx.SpawnEnemyProjectile({
				Origin = Vector3.new(boss.Position.X, pos.Y, boss.Position.Z), -- oyuncu kökü yüksekliğinde
				Direction = dir,
				Speed = attack.ProjectileSpeed or 45,
				Range = attack.ProjectileRange or attack.Range,
				Damage = attack.Damage,
				HitRadius = FIST_RADIUS,
				VisualId = FIST_VISUAL,
			}, source)
		end,
		-- Atılma boyunca her tick: boss'un değdiği oyuncu bir kez hasar alır.
		dash = function(boss, attack, _target, ctx, source)
			local hit: { [Player]: boolean } = boss.State.DashHit
			local reach = (attack.Width or 6) / 2 + PLAYER_RADIUS
			for _, player in ctx.GetPlayers() do
				if not hit[player] then
					local pos = ctx.GetPlayerPosition(player)
					if pos then
						local _, _, d = flatOffset(boss.Position, pos)
						if d <= reach then
							hit[player] = true
							ctx.DamagePlayer(player, attack.Damage, source)
						end
					end
				end
			end
		end,
	},
})
