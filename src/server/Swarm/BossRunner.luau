--!strict
-- Boss yapay zekâsı (motor tarafı). Boss da havuzdan gelen düz bir Types.Mob'dur; Humanoid yok.
--
-- Her tick:
--   1. Can oranına göre faz seçilir (Config Phases, HealthPercent azalan sırada).
--   2. Atılma (DashSpeed) sürüyorsa boss kilitli yönde koşar; saldırı fonksiyonu her tick çağrılır.
--   3. Uyarıdaki (telegraph) bir saldırı varsa boss durur; süre dolunca davranış modülünün
--      saldırı fonksiyonu çağrılır (hasar anı). Hits > 1 ise HitInterval arayla tekrar vurur.
--   3a. Hits > 1 olan atılma art arda atılır; MoveMultiplier'lı çoklu vuruşta boss vuruşlar arasında yavaşça kovalar.
--   3b. Zıplamada (LeapTime) uyarının son kısmında boss havadadır, iniş noktasına süzülür ve orada vurur.
--   0. Can yenileme (Config Regen varsa) ve faz geçişi: yeni fazın EnterAttack'i beklemeden sıraya girer
--      (ilk fazın EnterAttack'i bossun doğuşunda). FollowUp'lı saldırıdan sonra davranışın seçtiği oyuncuya
--      FollowUp saldırısı beklemeden gelir.
--   Zorluk: Config DifficultyOverrides o modun saldırı alanlarını ve faz listesini değiştirir (Resolve),
--      zorluğun BossCooldown'u bütün bekleme sürelerini çarpar (SetDifficulty).
--   4. Yoksa en yakın oyuncuyu kovalar (faz hız çarpanıyla) ve bu fazın saldırılarından bekleme
--      süresi dolmuş ve menzildekiler arasında en uzun süredir bekleyeni başlatır: yön kilitlenir (State.AimDir), istemciye
--      saldırının şeklinde (Shape) uyarı gider ve vuruşa kadar ekranda kalır.
-- Denge sayıları (Cooldown, Damage, Range, Telegraph ...) Config'te; davranış modülü sadece hasar anını yazar.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Behaviors = require(ServerScriptService.Server.Core.Behaviors)

local REGEN_RING = 64 -- son hasarların tutulduğu halka (15 Hz'de ~4 sn)
local LEAP_HEIGHT = 14 -- zıplamanın tepe yüksekliği (stud); iniş LeapTo'nun Y'sine döner
local FOLLOW_UP_TELEGRAPH = 0.25 -- kombonun sonraki vuruşları için kısa uyarı (sn), HitInterval'dan uzun olmaz

export type ChaseFn = (mob: Types.Mob, moveSpeed: number, dt: number) -> ()

local BossRunner = {}

-- Boss Config'i (zorluğa göre çözülmüş) -> saldırı ID -> saldırı (bir kez kurulur, döngüde arama yok).
local attacksOf: { [Types.BossConfig]: { [string]: Types.BossAttack } } = {}
-- Boss ID -> zorluk Id -> zorluğa göre çözülmüş Config.
local resolved: { [string]: { [string]: Types.BossConfig } } = {}
local difficultyId = "Normal"
local difficultyCooldown = 1
local difficultySpeed = 1 -- Difficulty.BossSpeed: hareket hızı (atılma hızları değişmez)

local function indexAttacks(config: Types.BossConfig)
	local byId = {}
	for _, attack in config.Attacks do
		byId[attack.Id] = attack
	end
	attacksOf[config] = byId
end
for _, config in Config.Bosses do
	indexAttacks(config)
end

-- Bossun bu zorluktaki hali: DifficultyOverrides'taki saldırı alanları ve faz listesi uygulanır (bir kez).
function BossRunner.Resolve(config: Types.BossConfig): Types.BossConfig
	local override = config.DifficultyOverrides and config.DifficultyOverrides[difficultyId]
	if override == nil then
		return config
	end
	local byMode = resolved[config.Id]
	if byMode == nil then
		byMode = {}
		resolved[config.Id] = byMode
	end
	local cached = byMode[difficultyId]
	if cached then
		return cached
	end
	local copy = table.clone(config)
	local patches = override.Attacks
	if patches then
		local attacks = table.clone(config.Attacks)
		for i, attack in attacks do
			local patch = patches[attack.Id]
			if patch then
				local patched = table.clone(attack) :: any
				for field, value in patch :: any do
					patched[field] = value
				end
				attacks[i] = patched
			end
		end
		copy.Attacks = attacks
	end
	copy.Phases = override.Phases or config.Phases
	indexAttacks(copy)
	byMode[difficultyId] = copy
	return copy
end

-- Run başlamadan: zorluk modu (DifficultyOverrides anahtarı) ve saldırı bekleme çarpanı.
function BossRunner.SetDifficulty(mode: Types.DifficultyMode)
	difficultyId = mode.Id
	difficultyCooldown = mode.BossCooldown or 1
	difficultySpeed = mode.BossSpeed or 1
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

local function farthestPlayer(position: Vector3, ctx: Types.Context): (Player?, number)
	local best: Player? = nil
	local bestDistance = -1
	for _, player in ctx.GetPlayers() do
		local pos = ctx.GetPlayerPosition(player)
		if pos then
			local dx, dz = pos.X - position.X, pos.Z - position.Z
			local d = math.sqrt(dx * dx + dz * dz)
			if d > bestDistance then
				best, bestDistance = player, d
			end
		end
	end
	return best, bestDistance
end

local random = Random.new()

local function randomPlayer(ctx: Types.Context): Player?
	local players = ctx.GetPlayers()
	if #players == 0 then
		return nil
	end
	return players[random:NextInteger(1, #players)]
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
		-- Zıplamanın halkası iniş yarıçapı (Width); Range orada kullanma mesafesidir.
		Length = if attack.LeapTime then attack.Width or 1 else attack.ProjectileRange or attack.Range,
		Width = if shape == "Cone" then attack.Angle or 90 else attack.Width or 4,
		Duration = duration,
	})
end

local function phaseIndexOf(boss: Types.Mob, config: Types.BossConfig): number
	local ratio = boss.Health / boss.MaxHealth
	local index = 1
	for i, candidate in config.Phases do
		if ratio <= candidate.HealthPercent then
			index = i
		end
	end
	return index
end

-- İstemciye bossun görsel durumu (sadece animasyon): ReplicatedStorage "BossAction" = "uid:faz:saldırı:sıra:yön".
-- Yön, saldırının kilitli yönü (State.AimDir) derece cinsinden (istemcinin yaw'ı: atan2(-x, -z)); model saldırı
-- boyunca o yöne döner.
-- Faz, modelin hangi görünümü (Kişi 3: Phase2 parçası) kullanacağıdır; saldırı boşsa sadece faz değişir.
-- EnterAttack'li faz geçişinde görünüm giriş saldırısı bitince değişir (dönüşüm animasyonu eski fazda oynar).
local actionSeq = 0
local function showAction(boss: Types.Mob, attackId: string)
	actionSeq = (actionSeq + 1) % 1000
	local aim: Vector3 = boss.State.AimDir or Vector3.new(0, 0, 1)
	local yaw = math.round(math.deg(math.atan2(-aim.X, -aim.Z)))
	ReplicatedStorage:SetAttribute(
		"BossAction",
		`{boss.Uid}:{boss.State.VisualPhase or 1}:{attackId}:{actionSeq}:{yaw}`
	)
end

-- Dost boss (Swarm/Allies) vururken aynı animasyonu oynatır.
BossRunner.ShowAction = showAction

-- Bekleyen faz görünümü sadece fazın giriş saldırısı (dönüşüm) bitince açılır; faz eşiği başka bir
-- saldırının ortasında geçilirse o saldırının bitişi görünümü değiştirmez.
local function finishVisualPhase(boss: Types.Mob, finished: Types.BossAttack)
	local state = boss.State
	if state.NextVisualPhase and state.TransformStarted and finished.Id == state.NextVisualAttack then
		state.VisualPhase, state.NextVisualPhase, state.NextVisualAttack = state.NextVisualPhase, nil, nil
		state.TransformStarted = nil
		showAction(boss, "")
	end
end

local function setRegenState(state: { [string]: any }, value: string)
	if state.RegenShown ~= value then
		state.RegenShown = value
		ReplicatedStorage:SetAttribute("BossRegen", value) -- istemci: "", "Normal", "Fast", "Paused", "Off"
	end
end

-- Can yenileme: son Window sn'deki hasara göre hızlanır, normal yeniler ya da durur.
local function tickRegen(
	boss: Types.Mob,
	config: Types.BossConfig,
	phase: Types.BossPhase,
	ctx: Types.Context,
	dt: number,
	now: number
)
	local regen = config.Regen
	local state = boss.State
	if regen == nil then
		setRegenState(state, "")
		return
	end
	local times: { number } = state.DmgTimes
	local amounts: { number } = state.DmgAmounts
	if times == nil then
		times, amounts = table.create(REGEN_RING, -math.huge), table.create(REGEN_RING, 0)
		state.DmgTimes, state.DmgAmounts, state.DmgNext = times, amounts, 1
		state.LastHealth = boss.Health
		state.RegenGained, state.PausedUntil = 0, 0
	end
	-- Son tick'ten beri alınan hasar (can sadece hasarla düşer; yenilemeyi aşağıda biz ekliyoruz).
	local taken = math.max(state.LastHealth - boss.Health, 0)
	if taken > 0 then
		local i = state.DmgNext
		times[i], amounts[i] = now, taken
		state.DmgNext = i % REGEN_RING + 1
	end
	local windowDamage = 0
	for i = 1, REGEN_RING do
		if now - times[i] <= regen.Window then
			windowDamage += amounts[i]
		end
	end
	local threshold = regen.ThresholdPerPlayer * math.max(#ctx.GetPlayers(), 1)
	if windowDamage >= threshold then
		state.PausedUntil = now + regen.PauseTime
	end

	local cap = regen.MaxPerPhase * boss.MaxHealth
	local mode: string
	local rate = 0
	if state.RegenGained >= cap then
		mode = "Off"
	elseif now < state.PausedUntil then
		mode = "Paused"
	elseif windowDamage < threshold / 2 then
		mode, rate = "Fast", regen.Rate * regen.FastMultiplier
	else
		mode, rate = "Normal", regen.Rate
	end
	if rate > 0 and boss.Health < boss.MaxHealth then
		local heal = math.min(
			rate * (phase.RegenMultiplier or 1) * boss.MaxHealth * dt,
			boss.MaxHealth - boss.Health,
			cap - state.RegenGained
		)
		boss.Health += heal
		state.RegenGained += heal
	end
	state.LastHealth = boss.Health
	setRegenState(state, mode)
end

-- Saldırının sesi (Config/Sounds BossSounds): vuruş anında, atılmada kalkışta. Çok vuruşluda BossSoundGap'ten sık çalmaz.
local function playSound(boss: Types.Mob, bossId: string, attack: Types.BossAttack, ctx: Types.Context, now: number)
	local sounds = Config.Sounds.BossSounds[bossId]
	local names = sounds and sounds[attack.Id]
	if names == nil or #names == 0 then
		return
	end
	local heard: { [string]: { At: number, Turn: number } } = boss.State.Heard
	if heard == nil then
		heard = {} -- boss başına bir kez
		boss.State.Heard = heard
	end
	local last = heard[attack.Id]
	if last == nil then
		last = { At = -math.huge, Turn = 0 }
		heard[attack.Id] = last
	end
	if now - last.At < Config.Sounds.BossSoundGap then
		return
	end
	last.At = now
	last.Turn = last.Turn % #names + 1
	ctx.PlaySound(nil, names[last.Turn])
	local layers = Config.Sounds.BossLayers[bossId]
	local extra = layers and layers[attack.Id]
	if extra and #extra > 0 then
		ctx.PlaySound(nil, extra[(last.Turn - 1) % #extra + 1])
	end
end

local function startAttack(
	boss: Types.Mob,
	attack: Types.BossAttack,
	target: Player,
	definition: Behaviors.BossDefinition,
	ctx: Types.Context,
	now: number
)
	local state = boss.State
	local targetPos = ctx.GetPlayerPosition(target)
	state.AimDir = if targetPos then flatDirection(boss.Position, targetPos) else Vector3.new(0, 0, 1)
	state.Pending = attack
	state.Target = target
	state.HitsLeft = attack.Hits or 1
	state.FireTime = now + attack.Telegraph
	showAction(boss, attack.Id)
	local prepare = definition.Prepare and definition.Prepare[attack.Id]
	if attack.LeapTime then
		-- Zıplama: iniş noktası şimdi kilitlenir, halka oraya çizilir.
		local landing = if targetPos then Vector3.new(targetPos.X, boss.Position.Y, targetPos.Z) else boss.Position
		state.LeapFrom, state.LeapTo = boss.Position, landing
		ctx.SpawnTelegraph({
			Shape = "Circle",
			Position = landing,
			Direction = state.AimDir,
			Length = attack.Width or 1,
			Width = 4,
			Duration = attack.Telegraph,
		})
	elseif prepare then
		prepare(boss, attack, target, ctx)
	else
		showTelegraph(boss, attack, ctx, attack.Telegraph)
	end
end

function BossRunner.Tick(
	boss: Types.Mob,
	config: Types.BossConfig,
	definition: Behaviors.BossDefinition,
	ctx: Types.Context,
	dt: number,
	chase: ChaseFn
)
	config = BossRunner.Resolve(config)
	local state = boss.State
	local now = ctx.Now()
	local source: Types.DamageSource = { Owner = nil, SourceId = config.Id, Mob = boss, MobUid = boss.Uid }

	-- Faz geçişi: yeni fazın giriş saldırısı sıraya girer; fazda geri kazanılan can sayacı sıfırlanır.
	-- Faz geri dönmez: yenilemeyle can eşiğin üstüne çıksa da boss girdiği fazda kalır.
	local phaseIndex = phaseIndexOf(boss, config)
	if state.PhaseIndex == nil then
		state.PhaseIndex = phaseIndex
		state.VisualPhase = phaseIndex
		-- Doğuş: ilk fazın giriş saldırısı (ör. Demon Lord'un kükremesi) beklemeden sıraya girer.
		local first = config.Phases[phaseIndex].EnterAttack
		if first then
			state.Forced = attacksOf[config][first]
		end
	elseif phaseIndex > state.PhaseIndex then
		state.PhaseIndex = phaseIndex
		state.RegenGained = 0
		local entered = config.Phases[phaseIndex]
		if entered.EnterInvulnerable then
			state.InvulnerableUntil = now + entered.EnterInvulnerable
			state.InvulnerableFrom = now
			state.HealFrom = boss.Health
		end
		if entered.EnterAttack then
			state.Forced = attacksOf[config][entered.EnterAttack]
			state.NextVisualPhase = phaseIndex
			state.NextVisualAttack = entered.EnterAttack
		else
			state.VisualPhase = phaseIndex
			showAction(boss, "")
		end
	end
	local phase = config.Phases[state.PhaseIndex]
	if now < (state.InvulnerableUntil or 0) then
		-- Faz geçişi dokunulmazlığı: hasar alınmaz (SwarmService DealDamage), yenileme bekler.
		state.Invulnerable = true
		setRegenState(state, "Invulnerable")
		-- EnterHealTo: dokunulmazlık boyunca can kademeli hedef orana dolar (eksik can; hedef altındaysa).
		local healTo = phase.EnterHealTo
		local from: number? = state.HealFrom
		if healTo and from and phase.EnterInvulnerable then
			local t = math.clamp((now - state.InvulnerableFrom) / phase.EnterInvulnerable, 0, 1)
			local target = boss.MaxHealth * healTo
			if target > from then
				boss.Health = math.max(boss.Health, from + (target - from) * t)
			end
		end
		state.LastHealth = boss.Health
	else
		state.Invulnerable = nil
		tickRegen(boss, config, phase, ctx, dt, now)
	end

	-- Atılma: kilitli yönde koşar, yol bitince ya da hedef oyundan çıkınca durur.
	local dashing: Types.BossAttack? = state.Dashing
	if dashing then
		local speed = dashing.DashSpeed or 0
		local step = math.min(speed * dt, state.DashLeft)
		local aim: Vector3 = state.AimDir
		state.DashFrom = boss.Position -- davranış bu tick'te alınan yol parçasını kontrol edebilir
		boss.Position += aim * step
		state.DashLeft -= step
		local target: Player? = state.Target
		if target and target.Parent then
			definition.Attacks[dashing.Id](boss, dashing, target, ctx, source)
		end
		if state.DashLeft <= 1e-3 then
			state.Dashing = nil
			-- Art arda atılma (Hits > 1): hedefe yeniden döner, kısa uyarıdan sonra tekrar atılır.
			local left = (state.HitsLeft or 1) - 1
			local targetPos = if target and target.Parent then ctx.GetPlayerPosition(target) else nil
			if left > 0 and targetPos then
				local interval = dashing.HitInterval or 0.5
				state.HitsLeft = left
				state.AimDir = flatDirection(boss.Position, targetPos)
				state.Pending = dashing
				state.FireTime = now + interval
				showTelegraph(boss, dashing, ctx, interval)
			else
				state.Target, state.HitsLeft = nil, nil
			end
		end
		return
	end

	local pending: Types.BossAttack? = state.Pending
	if pending then
		-- Zıplama sadece ilk vuruşta; çok vuruşlu zıplamada (Hits > 1) sonraki vuruşlar indiği yerde.
		local leapTime = if (state.HitsLeft or 1) == (pending.Hits or 1) then pending.LeapTime else nil
		if now < state.FireTime then
			if leapTime and now >= state.FireTime - leapTime then
				-- Havada: iniş noktasına süzülür, temas hasarı vermez.
				state.Airborne = true
				local t = 1 - (state.FireTime - now) / leapTime
				boss.Position = (state.LeapFrom :: Vector3):Lerp(state.LeapTo, t)
					+ Vector3.new(0, 4 * LEAP_HEIGHT * t * (1 - t), 0) -- yay: ortada en yüksek
			end
			local moveMultiplier = pending.MoveMultiplier
			if moveMultiplier and (state.HitsLeft or 1) < (pending.Hits or 1) then
				-- Vuruşlar arasında yavaşça kovalar (alan bossla birlikte gider).
				chase(boss, config.MoveSpeed * phase.MoveSpeedMultiplier * difficultySpeed * moveMultiplier, dt)
			end
			return -- uyarı sürüyor: boss yerinde durur (zıplamada havada)
		end
		if leapTime then
			-- İniş: hedef oyundan çıkmış olsa da boss yere iner.
			boss.Position = state.LeapTo
			state.Airborne, state.LeapFrom, state.LeapTo = nil, nil, nil
		end
		local target: Player? = state.Target
		if target == nil or target.Parent == nil then
			state.Pending, state.Target = nil, nil
			finishVisualPhase(boss, pending)
			return
		end
		if pending.DashSpeed then
			state.Pending = nil
			state.Dashing = pending
			state.DashLeft = pending.Range
			playSound(boss, config.Id, pending, ctx, now)
			state.DashHit = {} -- atılma başına bir kez: her oyuncu bir atılmada en fazla bir kez vurulur
			return
		end
		local hitsLeft = state.HitsLeft or 1
		if pending.Persist and hitsLeft == (pending.Hits or 1) and hitsLeft > 1 then
			-- Süreli alan: tüm vuruş süresi boyunca yerde kalan tek uyarı.
			showTelegraph(boss, pending, ctx, (hitsLeft - 1) * (pending.HitInterval or 0.35))
		end
		definition.Attacks[pending.Id](boss, pending, target, ctx, source)
		playSound(boss, config.Id, pending, ctx, now)
		hitsLeft -= 1
		if hitsLeft > 0 then
			-- Kombo / süreli alan: aynı yöne sonraki vuruş.
			local interval = pending.HitInterval or 0.35
			state.HitsLeft = hitsLeft
			state.FireTime = now + interval
			if pending.MoveMultiplier then
				-- Hareketli alan: her vuruşta bossun yeni yerinde, bir sonraki vuruşa kadar.
				showTelegraph(boss, pending, ctx, interval)
			elseif not pending.Persist then
				showTelegraph(boss, pending, ctx, math.min(FOLLOW_UP_TELEGRAPH, interval))
			end
			return
		end
		state.Pending, state.Target, state.HitsLeft = nil, nil, nil
		finishVisualPhase(boss, pending)
		local followUp: Player? = state.FollowUpTarget
		state.FollowUpTarget = nil
		if pending.FollowUp and followUp and followUp.Parent then
			state.Forced = attacksOf[config][pending.FollowUp]
			state.ForcedTarget = followUp
		end
		if pending.Recovery then
			state.RecoverUntil = now + pending.Recovery -- toparlanma: bu süre yeni saldırı başlamaz
		end
		return
	end

	local target, distance = nearestPlayer(boss.Position, ctx)
	local forced: Types.BossAttack? = state.Forced
	if forced and target then
		state.Forced = nil
		local forcedTarget: Player? = state.ForcedTarget
		state.ForcedTarget = nil
		-- Faz görünümü bu (zorunlu giriş) saldırısı bitince açılır; araya giren eski saldırı sayılmaz.
		state.TransformStarted = state.NextVisualPhase ~= nil
		local victim = if forcedTarget and forcedTarget.Parent then forcedTarget else target
		startAttack(boss, forced, victim, definition, ctx, now)
		return
	end

	chase(boss, config.MoveSpeed * phase.MoveSpeedMultiplier * difficultySpeed, dt)
	if target == nil or now < (state.RecoverUntil or 0) then
		return
	end
	local nextAttack: { [string]: number } = state.NextAttack
	if nextAttack == nil then
		nextAttack = {} -- boss başına bir kez
		state.NextAttack = nextAttack
	end
	local attacks = attacksOf[config]
	local cooldownMultiplier = (phase.CooldownMultiplier or 1) * difficultyCooldown
	-- Hazır ve menzildeki saldırılardan en uzun süredir bekleyeni seçilir (eşitlikte liste sırası):
	-- kısa beklemeli saldırılar uzun beklemelileri aç bırakmaz.
	-- TargetFarthest saldırılar (zıplama) en uzaktaki oyuncuyu hedefler; sadece gerekince hesaplanır.
	local far: Player?, farDistance = nil, 0
	local chosen: Types.BossAttack? = nil
	local chosenReady = math.huge
	for _, attackId in phase.Attacks do
		local attack = attacks[attackId]
		local readyAt = nextAttack[attackId] or 0
		if now >= readyAt and readyAt < chosenReady then
			local d = distance
			if attack.TargetFarthest then
				if far == nil then
					far, farDistance = farthestPlayer(boss.Position, ctx)
				end
				d = farDistance
			end
			if d <= attack.Range then
				chosen, chosenReady = attack, readyAt
			end
		end
	end
	if chosen then
		nextAttack[chosen.Id] = now + chosen.Cooldown * cooldownMultiplier
		local victim = if chosen.TargetFarthest and far
			then far
			elseif chosen.TargetRandom then randomPlayer(ctx) or target
			else target
		startAttack(boss, chosen, victim, definition, ctx, now)
	end
end

return BossRunner
