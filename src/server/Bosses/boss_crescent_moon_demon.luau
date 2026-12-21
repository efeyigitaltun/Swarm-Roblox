--!strict
-- The Demon of the Crescent Moon davranışı: hasar anları ve infaz kesiklerinin yerleri. Uyarı, yön kilidi,
-- kombo, atılma, zıplama ve faz geçişi motorda (Swarm/BossRunner); sayılar Config'te.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Behaviors = require(ServerScriptService.Server.Core.Behaviors)
local Types = require(ReplicatedStorage.Shared.Types)

local PLAYER_RADIUS = 1.5
local BARRAGE_VISUAL = "CrescentBarrage"
local BARRAGE_HIT_RADIUS = 2
-- Kişi 3: Assets/Projectiles/CrescentGreatSlash (~38 stud), CrescentSlash (~19 stud) ve CrescentBarrage
-- (~14 stud). Yoksa istemci Crescent modelini büyütüp kullanır (ProjectileRenderer).
local GREAT_SLASH_VISUAL = "CrescentGreatSlash"
local SLASH_VISUAL = "CrescentSlash"

local function flatOffset(from: Vector3, to: Vector3): (number, number, number)
	local dx, dz = to.X - from.X, to.Z - from.Z
	return dx, dz, math.sqrt(dx * dx + dz * dz)
end

local function damageInRadius(
	center: Vector3,
	radius: number,
	damage: number,
	ctx: Types.Context,
	source: Types.DamageSource
)
	for _, player in ctx.GetPlayers() do
		local pos = ctx.GetPlayerPosition(player)
		if pos then
			local _, _, d = flatOffset(center, pos)
			if d <= radius + PLAYER_RADIUS then
				ctx.DamagePlayer(player, damage, source)
			end
		end
	end
end

-- Bir noktanın XZ'de [a, b] doğru parçasına uzaklığı (hızlı atılmada oyuncu iki tick arasında kalmasın).
local function segmentDistance(p: Vector3, a: Vector3, b: Vector3): number
	local abx, abz = b.X - a.X, b.Z - a.Z
	local lengthSq = abx * abx + abz * abz
	local t = if lengthSq > 1e-6 then math.clamp(((p.X - a.X) * abx + (p.Z - a.Z) * abz) / lengthSq, 0, 1) else 0
	local dx, dz = p.X - (a.X + abx * t), p.Z - (a.Z + abz * t)
	return math.sqrt(dx * dx + dz * dz)
end

-- Atılma boyunca her tick: bu tick'te alınan yol parçasına değen oyuncu atılma başına bir kez hasar alır.
local function dash(
	boss: Types.Mob,
	attack: Types.BossAttack,
	_target: Player,
	ctx: Types.Context,
	source: Types.DamageSource
)
	local hit: { [Player]: boolean } = boss.State.DashHit
	local from: Vector3 = boss.State.DashFrom or boss.Position
	local reach = (attack.Width or 6) / 2 + PLAYER_RADIUS
	for _, player in ctx.GetPlayers() do
		if not hit[player] then
			local pos = ctx.GetPlayerPosition(player)
			if pos then
				if segmentDistance(pos, from, boss.Position) <= reach then
					hit[player] = true
					ctx.DamagePlayer(player, attack.Damage, source)
				end
			end
		end
	end
end

-- Infaz: her oyuncunun yerine, bossa bakan yönde bir kesik şeridi kilitlenir ve uyarısı çizilir.
local function prepareExecution(boss: Types.Mob, attack: Types.BossAttack, _target: Player, ctx: Types.Context)
	local length = attack.ProjectileRange or attack.Range
	local lines: { { Center: Vector3, Dir: Vector3 } } = {}
	for _, player in ctx.GetPlayers() do
		local pos = ctx.GetPlayerPosition(player)
		if pos then
			local dx, dz, d = flatOffset(boss.Position, pos)
			local dir = if d > 1e-3 then Vector3.new(dx / d, 0, dz / d) else Vector3.new(0, 0, 1)
			local center = Vector3.new(pos.X, boss.Position.Y, pos.Z)
			table.insert(lines, { Center = center, Dir = dir })
			ctx.SpawnTelegraph({
				Shape = "Line",
				Position = center - dir * (length / 2),
				Direction = dir,
				Length = length,
				Width = attack.Width or 14,
				Duration = attack.Telegraph,
			})
		end
	end
	boss.State.ExecutionLines = lines
end

return Behaviors.boss({
	Id = "boss_crescent_moon_demon",
	Prepare = {
		lunar_execution = prepareExecution,
	},
	Attacks = {
		-- Kilitli yönde tek, geniş bir hilal mermisi.
		crescent_slash = function(boss, attack, target, ctx, source)
			local pos = ctx.GetPlayerPosition(target)
			local y = if pos then pos.Y else boss.Position.Y
			ctx.SpawnEnemyProjectile({
				Origin = Vector3.new(boss.Position.X, y, boss.Position.Z),
				Direction = boss.State.AimDir,
				Speed = attack.ProjectileSpeed or 50,
				Range = attack.ProjectileRange or attack.Range,
				Damage = attack.Damage,
				HitRadius = (attack.Width or 10) / 2,
				VisualId = SLASH_VISUAL, -- 19 stud'luk hilal (genişlik 22)
			}, source)
		end,
		-- Tek büyük kesik: kilitli yöne, Width genişliğinde.
		great_slash = function(boss, attack, target, ctx, source)
			local pos = ctx.GetPlayerPosition(target)
			local y = if pos then pos.Y else boss.Position.Y
			ctx.SpawnEnemyProjectile({
				Origin = Vector3.new(boss.Position.X, y, boss.Position.Z),
				Direction = boss.State.AimDir,
				Speed = attack.ProjectileSpeed or 45,
				Range = attack.ProjectileRange or attack.Range,
				Damage = attack.Damage,
				HitRadius = (attack.Width or 24) / 2,
				VisualId = GREAT_SLASH_VISUAL,
			}, source)
		end,
		-- Her vuruş: kilitli yöndeki koninin (Angle) içine rastgele açıyla bir geniş hilal.
		slash_barrage = function(boss, attack, target, ctx, source)
			local pos = ctx.GetPlayerPosition(target)
			local aim: Vector3 = boss.State.AimDir
			local half = math.rad((attack.Angle or 30) / 2)
			local angle = math.atan2(aim.Z, aim.X) + (math.random() * 2 - 1) * half
			local y = if pos then pos.Y else boss.Position.Y
			ctx.SpawnEnemyProjectile({
				Origin = Vector3.new(boss.Position.X, y, boss.Position.Z),
				Direction = Vector3.new(math.cos(angle), 0, math.sin(angle)),
				Speed = attack.ProjectileSpeed or 55,
				Range = attack.ProjectileRange or attack.Range,
				Damage = attack.Damage,
				HitRadius = attack.ProjectileRadius or 6,
				VisualId = SLASH_VISUAL,
			}, source)
		end,
		-- Yarım ay savuruşu: önündeki Angle'lık yarım dairede Range içindeki herkes bir kez vurulur.
		half_moon_sweep = function(boss, attack, _target, ctx, source)
			local aim: Vector3 = boss.State.AimDir
			local minDot = math.cos(math.rad((attack.Angle or 180) / 2))
			for _, player in ctx.GetPlayers() do
				local pos = ctx.GetPlayerPosition(player)
				if pos then
					local dx, dz, d = flatOffset(boss.Position, pos)
					if d <= attack.Range + PLAYER_RADIUS then
						if d <= PLAYER_RADIUS * 2 or (dx * aim.X + dz * aim.Z) / d >= minDot - 1e-6 then
							ctx.DamagePlayer(player, attack.Damage, source)
						end
					end
				end
			end
		end,
		-- Kombo: ilk vuruşlar dar koni, son vuruş (HitsLeft == 1) geniş yatay kesik.
		moon_dance = function(boss, attack, _target, ctx, source)
			local final = (boss.State.HitsLeft or 1) == 1
			local angle = if final then attack.FinalAngle or 180 else attack.Angle or 90
			local range = if final then attack.FinalRange or attack.Range else attack.Range
			local damage = if final then attack.FinalDamage or attack.Damage else attack.Damage
			local aim: Vector3 = boss.State.AimDir
			local minDot = math.cos(math.rad(angle / 2))
			for _, player in ctx.GetPlayers() do
				local pos = ctx.GetPlayerPosition(player)
				if pos then
					local dx, dz, d = flatOffset(boss.Position, pos)
					if d <= range + PLAYER_RADIUS then
						if d <= PLAYER_RADIUS * 2 or (dx * aim.X + dz * aim.Z) / d >= minDot then
							ctx.DamagePlayer(player, damage, source)
						end
					end
				end
			end
		end,
		piercing_moon = dash,
		moon_pursuit = dash,
		-- İniş anı: boss iniş noktasında; Width yarıçaplı halkadaki herkes vurulur.
		moonfall = function(boss, attack, _target, ctx, source)
			damageInRadius(boss.Position, attack.Width or 12, attack.Damage, ctx, source)
		end,
		-- Her yöne eşit aralıklı Count hilal.
		crescent_barrage = function(boss, attack, target, ctx, source)
			local pos = ctx.GetPlayerPosition(target)
			local y = if pos then pos.Y else boss.Position.Y
			local count = attack.Count or 16
			local origin = Vector3.new(boss.Position.X, y, boss.Position.Z)
			local group: { [Player]: boolean } = {} -- salvo bir oyuncuya en fazla bir kez vurur
			-- Çok dalgada (Hits > 1) her ikinci dalga yarım aralık kayar: ilk dalganın boşluklarından çıkar.
			local wave = (attack.Hits or 1) - (boss.State.HitsLeft or 1)
			local offset = if wave % 2 == 1 then math.pi / count else 0
			for i = 1, count do
				local angle = (i - 1) / count * math.pi * 2 + offset
				ctx.SpawnEnemyProjectile({
					Origin = origin,
					Direction = Vector3.new(math.cos(angle), 0, math.sin(angle)),
					Speed = attack.ProjectileSpeed or 40,
					Range = attack.ProjectileRange or attack.Range,
					Damage = attack.Damage,
					HitRadius = attack.ProjectileRadius or BARRAGE_HIT_RADIUS,
					VisualId = BARRAGE_VISUAL,
					HitGroup = group,
				}, source)
			end
		end,
		-- Dönen kılıç: alan bossun o anki yeri (boss vuruşlar arasında kovalar).
		moon_wheel = function(boss, attack, _target, ctx, source)
			damageInRadius(boss.Position, attack.Range, attack.Damage, ctx, source)
		end,
		-- Kilitli kesik şeritlerinden birinin içindeki oyuncu bir kez vurulur.
		lunar_execution = function(boss, attack, _target, ctx, source)
			local lines: { { Center: Vector3, Dir: Vector3 } }? = boss.State.ExecutionLines
			if lines == nil then
				return
			end
			local halfLength = (attack.ProjectileRange or attack.Range) / 2 + PLAYER_RADIUS
			local halfWidth = (attack.Width or 14) / 2 + PLAYER_RADIUS
			for _, player in ctx.GetPlayers() do
				local pos = ctx.GetPlayerPosition(player)
				if pos then
					for _, line in lines do
						local dx, dz = pos.X - line.Center.X, pos.Z - line.Center.Z
						local along = dx * line.Dir.X + dz * line.Dir.Z
						local across = math.abs(dx * line.Dir.Z - dz * line.Dir.X)
						if math.abs(along) <= halfLength and across <= halfWidth then
							ctx.DamagePlayer(player, attack.Damage, source)
							break -- üst üste şeritte bir kez
						end
					end
				end
			end
			boss.State.ExecutionLines = nil
		end,
	},
})
