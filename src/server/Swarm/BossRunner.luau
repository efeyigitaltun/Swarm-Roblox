--!strict
-- Boss yapay zekâsı (motor tarafı). Boss da havuzdan gelen düz bir Types.Mob'dur; Humanoid yok.
--
-- Her tick:
--   1. Can oranına göre faz seçilir (Config Phases, HealthPercent azalan sırada).
--   2. Uyarıdaki (telegraph) bir saldırı varsa boss durur; süre dolunca davranış modülünün
--      saldırı fonksiyonu çağrılır (hasar anı).
--   3. Yoksa en yakın oyuncuyu kovalar (faz hız çarpanıyla) ve bu fazın saldırılarından bekleme
--      süresi dolmuş ve menzildeki ilkini başlatır: istemciye "BossTelegraph" uyarı halkası gider.
-- Denge sayıları (Cooldown, Damage, Range, Telegraph) Config'te; davranış modülü sadece hasar anını yazar.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Behaviors = require(ServerScriptService.Server.Core.Behaviors)

local TELEGRAPH_EFFECT = "BossTelegraph"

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

	local pending: Types.BossAttack? = state.Pending
	if pending then
		if now < state.FireTime then
			return -- uyarı sürüyor: boss yerinde durur
		end
		state.Pending = nil
		local target: Player? = state.Target
		state.Target = nil
		if target and target.Parent then
			definition.Attacks[pending.Id](boss, pending, target, ctx, { Owner = nil, SourceId = config.Id })
		end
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
	for _, attackId in phase.Attacks do
		local attack = attacks[attackId]
		if now >= (nextAttack[attackId] or 0) and distance <= attack.Range then
			nextAttack[attackId] = now + attack.Cooldown
			state.Pending = attack
			state.Target = target
			state.FireTime = now + attack.Telegraph
			ctx.SpawnEffect({ EffectId = TELEGRAPH_EFFECT, Position = boss.Position, Radius = attack.Range })
			return
		end
	end
end

return BossRunner
