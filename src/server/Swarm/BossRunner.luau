--!strict
-- Boss yapay zekâsı (motor tarafı). Boss da havuzdan gelen düz bir Types.Mob'dur; Humanoid yok.
--
-- Her tick:
--   1. Can oranına göre faz seçilir (Config Phases, HealthPercent azalan sırada).
--   2. Atılma (DashSpeed) sürüyorsa boss kilitli yönde koşar; saldırı fonksiyonu her tick çağrılır.
--   3. Uyarıdaki (telegraph) bir saldırı varsa boss durur; süre dolunca davranış modülünün
--      saldırı fonksiyonu çağrılır (hasar anı). Hits > 1 ise HitInterval arayla tekrar vurur.
--   4. Yoksa en yakın oyuncuyu kovalar (faz hız çarpanıyla) ve bu fazın saldırılarından bekleme
--      süresi dolmuş ve menzildeki ilkini başlatır: yön kilitlenir (State.AimDir), istemciye
--      saldırının şeklinde (Shape) uyarı gider ve vuruşa kadar ekranda kalır.
-- Denge sayıları (Cooldown, Damage, Range, Telegraph ...) Config'te; davranış modülü sadece hasar anını yazar.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Behaviors = require(ServerScriptService.Server.Core.Behaviors)

local FOLLOW_UP_TELEGRAPH = 0.25 -- kombonun sonraki vuruşları için kısa uyarı (sn), HitInterval'dan uzun olmaz

export type ChaseFn = (mob: Types.Mob, moveSpeed: number, dt: number) -> ()

local BossRunner = {}

-- Boss ID -> saldırı ID -> Config saldırısı (bir kez kurulur, döngüde arama yok).
local attacksOf: { [string]: { [string]: Types.BossAttack } } = {}
for id, config in Config.Bosses do
	local byId = {}
	for _, attack in config.Attacks do
		byId[attack.Id] = attack
	end
	attacksOf[id] = byId
end

local function phaseOf(boss: Types.Mob, config: Types.BossConfig): Types.BossPhase
	local ratio = boss.Health / boss.MaxHealth
	local phase = config.Phases[1]
	for _, candidate in config.Phases do
		if ratio <= candidate.HealthPercent then
			phase = candidate
		end
	end
	return phase
end

local function nearestPlayer(position: Vector3, ctx: Types.Context): (Player?, number)
	local best: Player? = nil
	local bestDistance = math.huge
	for _, player in ctx.GetPlayers() do
		local pos = ctx.GetPlayerPosition(player)
		if pos then
			local dx, dz = pos.X - position.X, pos.Z - position.Z
			local d = math.sqrt(dx * dx + dz * dz)
			if d < bestDistance then
				best, bestDistance = player, d
			end
		end
	end
	return best, bestDistance
end

local function flatDirection(from: Vector3, to: Vector3): Vector3
	local delta = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	if delta.Magnitude < 1e-3 then
		return Vector3.new(0, 0, 1)
	end
	return delta.Unit
end

local function showTelegraph(boss: Types.Mob, attack: Types.BossAttack, ctx: Types.Context, duration: number)
	local shape = attack.Shape or "Circle"
	ctx.SpawnTelegraph({
		Shape = shape,
		Position = boss.Position,
		Direction = boss.State.AimDir or Vector3.new(0, 0, 1),
		Length = attack.Range,
		Width = if shape == "Cone" then attack.Angle or 90 else attack.Width or 4,
		Duration = duration,
	})
end

function BossRunner.Tick(
	boss: Types.Mob,
	config: Types.BossConfig,
	definition: Behaviors.BossDefinition,
	ctx: Types.Context,
	dt: number,
	chase: ChaseFn
)
	local state = boss.State
	local now = ctx.Now()
	local source: Types.DamageSource = { Owner = nil, SourceId = config.Id }

	-- Atılma: kilitli yönde koşar, yol bitince ya da hedef oyundan çıkınca durur.
	local dashing: Types.BossAttack? = state.Dashing
	if dashing then
		local speed = dashing.DashSpeed or 0
		local step = math.min(speed * dt, state.DashLeft)
		local aim: Vector3 = state.AimDir
		boss.Position += aim * step
		state.DashLeft -= step
		local target: Player? = state.Target
		if target and target.Parent then
			definition.Attacks[dashing.Id](boss, dashing, target, ctx, source)
		end
		if state.DashLeft <= 1e-3 then
			state.Dashing = nil
			state.Target = nil
		end
		return
	end

	local pending: Types.BossAttack? = state.Pending
	if pending then
		if now < state.FireTime then
			return -- uyarı sürüyor: boss yerinde durur
		end
		local target: Player? = state.Target
		if target == nil or target.Parent == nil then
			state.Pending, state.Target = nil, nil
			return
		end
		if pending.DashSpeed then
			state.Pending = nil
			state.Dashing = pending
			state.DashLeft = pending.Range
			state.DashHit = {} -- atılma başına bir kez: her oyuncu bir atılmada en fazla bir kez vurulur
			return
		end
		definition.Attacks[pending.Id](boss, pending, target, ctx, source)
		local hitsLeft = (state.HitsLeft or 1) - 1
		if hitsLeft > 0 then
			-- Kombo: aynı yöne kısa uyarıyla sonraki vuruş.
			local interval = pending.HitInterval or 0.35
			state.HitsLeft = hitsLeft
			state.FireTime = now + interval
			showTelegraph(boss, pending, ctx, math.min(FOLLOW_UP_TELEGRAPH, interval))
			return
		end
		state.Pending, state.Target, state.HitsLeft = nil, nil, nil
		return
	end

	local phase = phaseOf(boss, config)
	chase(boss, config.MoveSpeed * phase.MoveSpeedMultiplier, dt)

	local target, distance = nearestPlayer(boss.Position, ctx)
	if target == nil then
		return
	end
	local nextAttack: { [string]: number } = state.NextAttack
	if nextAttack == nil then
		nextAttack = {} -- boss başına bir kez
		state.NextAttack = nextAttack
	end
	local attacks = attacksOf[config.Id]
	local cooldownMultiplier = phase.CooldownMultiplier or 1
	for _, attackId in phase.Attacks do
		local attack = attacks[attackId]
		if now >= (nextAttack[attackId] or 0) and distance <= attack.Range then
			nextAttack[attackId] = now + attack.Cooldown * cooldownMultiplier
			local targetPos = ctx.GetPlayerPosition(target)
			state.AimDir = if targetPos then flatDirection(boss.Position, targetPos) else Vector3.new(0, 0, 1)
			state.Pending = attack
			state.Target = target
			state.HitsLeft = attack.Hits or 1
			state.FireTime = now + attack.Telegraph
			showTelegraph(boss, attack, ctx, attack.Telegraph)
			return
		end
	end
end

return BossRunner
