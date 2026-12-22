--!strict
-- F2-2 Demon Lord davranışı: hasar anları ve kan dikenlerinin hedef noktaları. Uyarı, yön kilidi,
-- süreli alan, atılma hareketi, faz geçişi ve can yenileme motorda (Swarm/BossRunner).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Behaviors = require(ServerScriptService.Server.Core.Behaviors)
local Types = require(ReplicatedStorage.Shared.Types)

local PLAYER_RADIUS = 1.5
local SPIKE_SCATTER = 8 -- oyuncu sayısından fazla halka: rastgele bir oyuncunun bu kadar yakınına
-- Ekin: çağrılan mob sayısı 2.5 katı (6 + 1 -> 15 + 3).
local SUMMONS = { { Id = "mob_tiny_spider", Count = 15 }, { Id = "mob_bloated_spider", Count = 3 } }
local SUMMON_RADIUS_MIN, SUMMON_RADIUS_MAX = 7, 11

local random = Random.new()

local function flatDistance(a: Vector3, b: Vector3): number
	local dx, dz = a.X - b.X, a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

-- Bir noktanın XZ'de [a, b] doğru parçasına uzaklığı (hızlı atılmada oyuncu iki tick arasında kalmasın).
local function segmentDistance(p: Vector3, a: Vector3, b: Vector3): number
	local abx, abz = b.X - a.X, b.Z - a.Z
	local lengthSq = abx * abx + abz * abz
	local t = if lengthSq > 1e-6 then math.clamp(((p.X - a.X) * abx + (p.Z - a.Z) * abz) / lengthSq, 0, 1) else 0
	local cx, cz = a.X + abx * t, a.Z + abz * t
	local dx, dz = p.X - cx, p.Z - cz
	return math.sqrt(dx * dx + dz * dz)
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
		if pos and flatDistance(center, pos) <= radius + PLAYER_RADIUS then
			ctx.DamagePlayer(player, damage, source)
		end
	end
end

local function spikes(
	boss: Types.Mob,
	attack: Types.BossAttack,
	_target: Player,
	ctx: Types.Context,
	source: Types.DamageSource
)
	local points: { Vector3 }? = boss.State.SpikePoints
	if points == nil then
		return
	end
	local radius = attack.Width or 6
	-- Sersemleyenlerden bossa en yakını: BossRunner FollowUp (atılma) ile ona gelir.
	local pounce: Player? = nil
	local pounceDistance = math.huge
	for _, player in ctx.GetPlayers() do
		local pos = ctx.GetPlayerPosition(player)
		if pos then
			for _, point in points do
				if flatDistance(point, pos) <= radius + PLAYER_RADIUS then
					ctx.DamagePlayer(player, attack.Damage, source) -- üst üste halkada bir kez
					if attack.Stun then
						ctx.StunPlayer(player, attack.Stun)
						local d = flatDistance(boss.Position, pos)
						if d < pounceDistance then
							pounce, pounceDistance = player, d
						end
					end
					break
				end
			end
		end
	end
	boss.State.SpikePoints = nil
	boss.State.FollowUpTarget = pounce
	if pounce then
		-- Sersemleyen oyuncuya atılma gelene kadar temas hasarı binmesin.
		boss.NextContactTime = math.max(boss.NextContactTime, ctx.Now() + (attack.ContactGrace or 0))
	end
end

-- Halkalar: önce her oyuncunun altına birer tane, kalanlar rastgele oyuncuların yakınına.
local function prepareSpikes(boss: Types.Mob, attack: Types.BossAttack, _target: Player, ctx: Types.Context)
	local positions: { Vector3 } = {}
	for _, player in ctx.GetPlayers() do
		local pos = ctx.GetPlayerPosition(player)
		if pos then
			table.insert(positions, pos)
		end
	end
	local points: { Vector3 } = {}
	local count = attack.Count or 3
	if #positions > 0 then
		for i = 1, count do
			local base = if i <= #positions then positions[i] else positions[random:NextInteger(1, #positions)]
			if i > #positions then
				local angle = random:NextNumber() * math.pi * 2
				local r = random:NextNumber(attack.Width or 6, SPIKE_SCATTER + (attack.Width or 6))
				base += Vector3.new(math.cos(angle) * r, 0, math.sin(angle) * r)
			end
			points[i] = base
			ctx.SpawnTelegraph({
				Shape = "Circle",
				Position = base,
				Direction = Vector3.new(0, 0, 1),
				Length = attack.Width or 6,
				Width = 0,
				Duration = attack.Telegraph,
			})
		end
	end
	boss.State.SpikePoints = points
end

-- Çağırma uyarısı: mobların çıkacağı halka (Range kullanma mesafesidir, uyarı boyu değil).
local function prepareSummon(boss: Types.Mob, attack: Types.BossAttack, _target: Player, ctx: Types.Context)
	ctx.SpawnTelegraph({
		Shape = "Circle",
		Position = boss.Position,
		Direction = Vector3.new(0, 0, 1),
		Length = attack.Width or SUMMON_RADIUS_MAX,
		Width = 0,
		Duration = attack.Telegraph,
	})
end

-- Kırbaç saplaması (1. faz): kilitli yönün çevresinde Count çizgi, aralarında Angle derece.
local function whipDirections(boss: Types.Mob, attack: Types.BossAttack): { Vector3 }
	local aim: Vector3 = boss.State.AimDir or Vector3.new(0, 0, 1)
	local base = math.atan2(aim.Z, aim.X)
	local count = attack.Count or 3
	local spread = math.rad(attack.Angle or 15)
	local dirs: { Vector3 } = {}
	for i = 1, count do
		local angle = base + (i - (count + 1) / 2) * spread
		dirs[i] = Vector3.new(math.cos(angle), 0, math.sin(angle))
	end
	return dirs
end

local function prepareWhipLash(boss: Types.Mob, attack: Types.BossAttack, _target: Player, ctx: Types.Context)
	for _, dir in whipDirections(boss, attack) do
		ctx.SpawnTelegraph({
			Shape = "Line",
			Position = boss.Position,
			Direction = dir,
			Length = attack.Range,
			Width = attack.Width or 3,
			Duration = attack.Telegraph,
		})
	end
end

-- Kükreme uyarısı: bossun çevresinde halka (sersemletme uzaklığa bakmaz).
local function prepareRoar(boss: Types.Mob, attack: Types.BossAttack, _target: Player, ctx: Types.Context)
	ctx.SpawnTelegraph({
		Shape = "Circle",
		Position = boss.Position,
		Direction = Vector3.new(0, 0, 1),
		Length = attack.Width or 14,
		Width = 0,
		Duration = attack.Telegraph,
	})
end

-- Çizgi boyunca delici vuruş: [from, from + dir * length] parçasına değen her oyuncu bir kez.
local function damageLines(
	from: Vector3,
	dirs: { Vector3 },
	length: number,
	width: number,
	damage: number,
	ctx: Types.Context,
	source: Types.DamageSource
)
	local reach = width / 2 + PLAYER_RADIUS
	for _, player in ctx.GetPlayers() do
		local pos = ctx.GetPlayerPosition(player)
		if pos then
			for _, dir in dirs do
				if segmentDistance(pos, from, from + dir * length) <= reach then
					ctx.DamagePlayer(player, damage, source)
					break
				end
			end
		end
	end
end

-- Atılma boyunca her tick: bu tick'te alınan yol parçasına değen oyuncu bir kez hasar alır.
local function dash(
	boss: Types.Mob,
	attack: Types.BossAttack,
	_target: Player,
	ctx: Types.Context,
	source: Types.DamageSource
)
	local hit: { [Player]: boolean } = boss.State.DashHit
	local from: Vector3 = boss.State.DashFrom or boss.Position
	local reach = (attack.Width or 8) / 2 + PLAYER_RADIUS
	for _, player in ctx.GetPlayers() do
		if not hit[player] then
			local pos = ctx.GetPlayerPosition(player)
			if pos and segmentDistance(pos, from, boss.Position) <= reach then
				hit[player] = true
				ctx.DamagePlayer(player, attack.Damage, source)
			end
		end
	end
end

return Behaviors.boss({
	Id = "boss_demon_lord",
	Prepare = {
		blood_spikes = prepareSpikes,
		blood_spikes_p2 = prepareSpikes,
		summon = prepareSummon,
		whip_lash = prepareWhipLash,
		entry_roar = prepareRoar,
	},
	Attacks = {
		blood_wave = function(boss, attack, _target, ctx, source)
			local aim: Vector3 = boss.State.AimDir
			local minDot = math.cos(math.rad((attack.Angle or 60) / 2))
			for _, player in ctx.GetPlayers() do
				local pos = ctx.GetPlayerPosition(player)
				if pos then
					local dx, dz = pos.X - boss.Position.X, pos.Z - boss.Position.Z
					local d = math.sqrt(dx * dx + dz * dz)
					if d <= attack.Range + PLAYER_RADIUS then
						if d <= PLAYER_RADIUS * 2 or (dx * aim.X + dz * aim.Z) / d >= minDot then
							ctx.DamagePlayer(player, attack.Damage, source)
						end
					end
				end
			end
		end,
		blood_spikes = spikes,
		blood_spikes_p2 = spikes,
		-- Çağırma: halkadaki oyunculara hasar + kısa sersemletme, sonra örümcekler çıkar.
		summon = function(boss, attack, _target, ctx, source)
			local radius = attack.Width or SUMMON_RADIUS_MAX
			for _, player in ctx.GetPlayers() do
				local pos = ctx.GetPlayerPosition(player)
				if pos and flatDistance(boss.Position, pos) <= radius + PLAYER_RADIUS then
					if attack.Damage > 0 then
						ctx.DamagePlayer(player, attack.Damage, source)
					end
					if attack.Stun then
						ctx.StunPlayer(player, attack.Stun)
					end
				end
			end
			for _, entry in SUMMONS do
				for _ = 1, entry.Count * (attack.Count or 1) do
					local angle = random:NextNumber() * math.pi * 2
					local r = random:NextNumber(SUMMON_RADIUS_MIN, SUMMON_RADIUS_MAX)
					ctx.SpawnMob(entry.Id, boss.Position + Vector3.new(math.cos(angle) * r, 0, math.sin(angle) * r))
				end
			end
		end,
		counter = function(boss, attack, _target, ctx, source)
			damageInRadius(boss.Position, attack.Range, attack.Damage, ctx, source)
		end,
		tentacles = function(boss, attack, _target, ctx, source)
			-- Alan bossun o anki yeri: boss vuruşlar arasında MoveMultiplier hızıyla kovalar, alan onunla gider.
			damageInRadius(boss.Position, attack.Range, attack.Damage, ctx, source)
		end,
		blood_dash = dash,
		-- Dikenden sersemleyene atılma (bosslar oyuncuyu itmez, içinden geçer).
		-- Temas hasarı kombonun üstüne binmez (ContactGrace).
		spike_pounce = function(boss, attack, target, ctx, source)
			boss.NextContactTime = math.max(boss.NextContactTime, ctx.Now() + (attack.ContactGrace or 0))
			dash(boss, attack, target, ctx, source)
		end,
		-- Doğuşta kükreme: herkese sersemletme.
		entry_roar = function(_boss, attack, _target, ctx, source)
			for _, player in ctx.GetPlayers() do
				if attack.Damage > 0 then
					ctx.DamagePlayer(player, attack.Damage, source)
				end
				if attack.Stun then
					ctx.StunPlayer(player, attack.Stun)
				end
			end
		end,
		whip_lash = function(boss, attack, _target, ctx, source)
			local dirs = whipDirections(boss, attack)
			damageLines(boss.Position, dirs, attack.Range, attack.Width or 3, attack.Damage, ctx, source)
		end,
		whip_spear = function(boss, attack, _target, ctx, source)
			local aim: Vector3 = boss.State.AimDir or Vector3.new(0, 0, 1)
			damageLines(boss.Position, { aim }, attack.Range, attack.Width or 10, attack.Damage, ctx, source)
		end,
	},
})
