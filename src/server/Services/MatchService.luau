--!strict
-- Run sunucusunda run'ın yaşam döngüsü: başlangıç, bitiş, ödül ve lobiye dönüş.
--
--   * Lobi oyuncuları tek TeleportAsync ile getirir; TeleportData.Expected kaç kişi geleceğini söyler.
--     (Sunucudan gönderilir ama istemci join verisini değiştirebileceği için sadece 1..MaxPlayers
--     aralığında bir bekleme ipucu olarak kullanılır.)
--   * Beklenen herkes gelince ya da ilk oyuncudan RunWaitTime sn sonra run başlar.
--   * Her oyuncu profilinde kuşandığı silahla (EquippedWeapon) başlar.
--   * Dalgalar sürerken dalga tablosundaki zamanlarda bosslar gelir (ara boss, ana boss).
--   * Bitiş: ana boss (Kind = "MainBoss") ölünce zafer; run'da hayatta kimse kalmayınca yenilgi.
--     Config/EndlessNight Enabled ise ana boss ölünce run bitmez: Endless Night başlar (mod o an
--     bitirilmiş sayılır), dalgalar sonsuz sürer ve çıkış portalı açılır. Portala giren oyuncu o ana
--     kadarki ödülünü güncel çarpanla alıp çıkar; düşen son checkpoint'teki ödülünü alır.
--     Run durur, her oyuncuya özet gider (RunEnded), kazandığı altın profiline yazılır.
--     Ödüller kişiseldir (Core/RewardLedger): öldürülen her mob/bossun GoldDrop'u o an run'da
--     olan herkese yazılır; ölü kalınan sürede yazılmaz, dirilince devam eder.
--   * ResultScreenTime sn sonra herkes tek TeleportAsync ile lobiye (genel sunucu) döner;
--     profil oyuncu ayrılınca kaydedilir. Studio'da teleport yok: sunucu lobiye geri döner.
--   * Ölen oyuncu yeniden doğmaz, izleyicidir (istemci: RunController); diriltme taşıyla dirilir.
--     Herkes düşünce: ReviveWindow sn diriltme penceresi, sonra run durur ve yenilgi ekranı açılır
--     (ödül gösterilir, yazılmaz); orada da dirilen olursa run kaldığı yerden sürer. Taş satın alma
--     penceresi açıkken sayaç durur (aşağıda "Yenilgi saati").
--   * Zorluk modu: lobi TeleportData.Difficulty ile söyler (Studio: BeginLocalRun ya da Workspace
--     "SwarmDifficulty"). İstemci join verisini değiştirebileceği için sunucu her oyuncunun profilinde
--     modun açık olduğunu kontrol eder; değilse herkesin açtığı en yakın kolay moda düşer.
--     Ana boss yenilince oyuncuların hepsi bu modu "bitirmiş" sayılır ve sıradaki mod açılır.
--   * Analitik (Core/Analytics): onboarding adımları, "Run" funnel'ı (başladı, ara boss, ana boss,
--     zafer), RunEnded ve PlayerDied özel olayları, run sonu altını (Economy, Gold Source).
--   * Herkes çıkınca run durur (ayrılmış sunucu boşalınca Roblox kapatır).
--   * Studio'da: Workspace "SwarmAutoRun" = false ise run kendiliğinden başlamaz (testler için).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local TeleportService = game:GetService("TeleportService")

local Config = require(ReplicatedStorage.Shared.Config)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local Chests = require(ReplicatedStorage.Shared.Progression.Chests)
local Difficulty = require(ReplicatedStorage.Shared.Progression.Difficulty)
local Maps = require(ReplicatedStorage.Shared.Progression.Maps)
local Onboarding = require(ReplicatedStorage.Shared.Progression.Onboarding)
local Tree = require(ReplicatedStorage.Shared.Progression.PassiveTree)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local Analytics = require(ServerScriptService.Server.Core.Analytics)
local RewardLedger = require(ServerScriptService.Server.Core.RewardLedger)
local ServerRole = require(ServerScriptService.Server.Core.ServerRole)
local DataService = require(ServerScriptService.Server.Services.DataService)
local MapService = require(ServerScriptService.Server.Services.MapService)
local SwarmService = require(ServerScriptService.Server.Services.SwarmService)
local SecurityService = require(ServerScriptService.Server.Services.SecurityService)
local ShopService = require(ServerScriptService.Server.Services.ShopService)

local SETTINGS = Config.Lobby

local MatchService = {
	Name = "MatchService",
}

local active = false
local expected = 1
local waitToken = 0

-- Bu run'ın sayaçları (run başında sıfırlanır).
local ended = false
local kills = 0
local ledger = RewardLedger.new()
local starting = false
local requestedDifficulty: string? = nil -- Studio benzetimi (BeginLocalRun)
local requestedMap: string? = nil -- Studio benzetimi (BeginLocalRun)
local difficulty: Types.DifficultyMode = Difficulty.Get(Difficulty.DEFAULT) :: Types.DifficultyMode
local recipients: { Player } = {} -- her öldürmede yeniden doldurulur
local chestRandom = Random.new()
local roundsDone = 0 -- bu run'da tamamlanan raund (Config.Chests.RoundLength)
local firstRoundDone: { [Player]: boolean } = {} -- ilk raund chest puanını alan oyuncular
local runId = "" -- analitik funnel oturumu (her run'da yeni)
local runFunnelStep: { [Player]: number } = {} -- oyuncunun bu run'da ulaştığı Run funnel adımı

local map: Types.MapConfig = Maps.Resolve(nil)
local WAVES = Config.Waves[map.WaveSet].Waves
local ENDLESS = Config.EndlessNight

-- Endless Night durumu (run başında sıfırlanır).
type Snapshot = { Gold: number, Chests: number, Multiplier: number, Wave: number }
local endless = false
local endlessWave = 0
local checkpoints = 0
local snapshots: { [Player]: Snapshot } = {} -- son checkpoint'teki ödül (düşerse bu verilir)
local finished: { [Player]: boolean } = {} -- portaldan çıktı, ödülünü aldı
local speedVotes: { [Player]: boolean } = {} -- Endless Night x2 hız isteyenler
local reviving: { [Player]: boolean } = {} -- diriltme sürüyor (karakteri kendisi yerleştirir)
local fallenAt: { [Player]: number } = {} -- son düştüğü run anı (sn)
local leaving: { [Player]: boolean } = {} -- lobiye teleportu başladı (tekrar teleport edilmez)
local unlockedFor: { [Player]: string } = {} -- ana boss yenilince açılan mod (sonuç ekranı için)
local portal: BasePart? = nil
local portalTransparency = 0 -- haritadaki portalın asıl görünürlüğü
local checkDefeat: () -> () -- aşağıda tanımlı (portaldan çıkış da çağırır)

-- Analitik alanları: az çeşitli değerler (mod, oyuncu sayısı, dakika, dalga).
local function minuteField(time: number): string
	return `Minute - {math.floor(time / 60)}`
end

-- Run süresine göre başlamış en son dalganın sırası.
local function waveAt(time: number): number
	local index = 0
	for i, wave in WAVES do
		if wave.StartTime <= time then
			index = i
		end
	end
	return index
end

local function runFields(): { [string]: string }
	return Analytics.Fields(`Difficulty - {difficulty.Id}`, `Players - {#Players:GetPlayers()}`, `Map - {map.Id}`)
end

local function runStep(player: Player, step: number)
	if (runFunnelStep[player] or 0) >= step then
		return
	end
	runFunnelStep[player] = step
	Analytics.RunStepEvent(player, runId, step, runFields())
end

local function endlessMultiplier(): number
	local multiplier = math.min(1 + math.max(endlessWave - 1, 0) * ENDLESS.MultiplierPerWave, ENDLESS.MaxMultiplier)
	return math.floor(multiplier * 100 + 0.5) / 100
end

-- Run'da toplanan altın, zorluk çarpanıyla (run sonunda verilecek miktar). Oyuncunun "RunGold"
-- niteliği; sadece gösterim.
local function publishRunGold(player: Player)
	local multiplier = if endless then endlessMultiplier() else 1
	local goldGain = math.max(SwarmService.Context.GetStats(player).GoldGain or 0, -1)
	player:SetAttribute(
		"RunGold",
		math.floor(ledger:Get(player, "Gold") * multiplier * difficulty.Gold * (1 + goldGain) + 0.5)
	)
end

local function expectedFrom(player: Player): number
	local ok, joinData = pcall(function()
		return player:GetJoinData()
	end)
	local data = ok and type(joinData) == "table" and (joinData :: any).TeleportData
	local count = type(data) == "table" and (data :: any).Expected
	if type(count) ~= "number" or count ~= count then
		return 1
	end
	return math.clamp(math.floor(count), 1, SETTINGS.MaxPlayers)
end

local function difficultyFrom(player: Player): string?
	local ok, joinData = pcall(function()
		return player:GetJoinData()
	end)
	local data = ok and type(joinData) == "table" and (joinData :: any).TeleportData
	local id = type(data) == "table" and (data :: any).Difficulty
	return if type(id) == "string" and Difficulty.Get(id) then id else nil
end

local function mapFrom(player: Player): string?
	local ok, joinData = pcall(function()
		return player:GetJoinData()
	end)
	local data = ok and type(joinData) == "table" and (joinData :: any).TeleportData
	local id = type(data) == "table" and (data :: any).Map
	return if Maps.Get(id) then id else nil
end

-- Bu run'ın haritası: lobinin seçtiği (TeleportData.Map), Studio'da BeginLocalRun ya da "SwarmMap".
local function resolveMap(): string?
	local requested = requestedMap
	if requested == nil and RunService:IsStudio() then
		local override = workspace:GetAttribute("SwarmMap")
		requested = if Maps.Get(override) then override else nil
	end
	for _, player in Players:GetPlayers() do
		requested = requested or mapFrom(player)
	end
	return requested
end

local setSpawns: (run: boolean) -> () -- aşağıda tanımlı
local mapReady = false -- bu run sunucusunda harita etkinleşti

-- Haritayı Workspace'e koyar, doğma noktalarını motora verir.
local function activateMap()
	mapReady = true
	map = MapService:Activate(resolveMap())
	WAVES = Config.Waves[map.WaveSet].Waves
	SwarmService:SetSpawnPoints(MapService:GetMobSpawns(), MapService:GetBossSpawn())
	SwarmService:SetMobArea(MapService:GetMobArea())
	setSpawns(true)
end

-- Bu run'ın zorluğu: istenen mod, herkesin profilinde açık değilse açık olan en yakın kolay mod.
local function resolveDifficulty(): Types.DifficultyMode
	local requested = requestedDifficulty
	if requested == nil and RunService:IsStudio() then
		local override = workspace:GetAttribute("SwarmDifficulty")
		requested = if type(override) == "string" and Difficulty.Get(override) then override else nil
	end
	local cleared = {}
	for _, player in Players:GetPlayers() do
		requested = requested or difficultyFrom(player)
		local data = DataService:WaitForData(player, 10)
		table.insert(cleared, if data then data.ClearedDifficulties else {})
	end
	local id = Difficulty.Resolve(requested or Difficulty.DEFAULT, cleared)
	if requested and id ~= requested then
		warn(`[Match] {requested} herkeste açık değil, {id} oynanıyor`)
	end
	return Difficulty.Get(id) :: Types.DifficultyMode
end

local function publish(waiting: boolean)
	ReplicatedStorage:SetAttribute("RunWaiting", waiting)
	ReplicatedStorage:SetAttribute("RunExpected", expected)
end

-- Yenilgi saati: herkes düşünce run hemen bitmez, iki aşama vardır (checkDefeat başlatır):
--   "Window": ReviveWindow sn diriltme penceresi (izleme ekranındaki geri sayım);
--   "Result": run durur (SwarmService:SetPaused), yenilgi ekranı ResultScreenTime sn açık kalır. Ödül
--             önceden hesaplanır ve gösterilir ama yazılmaz; bu sürede biri dirilirse ödül iptal olur ve
--             run kaldığı yerden sürer, yoksa ödül yazılır ve herkes lobiye döner.
-- Ölü bir oyuncunun diriltme taşı satın alma penceresi açıkken saat durur (en fazla RevivePromptHold
-- sn; satın aldıysa makbuz gelene kadar en fazla ReviveReceiptWait sn).
-- İstemciye ReplicatedStorage nitelikleri: "DefeatPhase" (aşama), "DefeatAt" (saat akarken bitiş anı,
-- sunucu saati) ve "DefeatHeld" (saat dururken kalan sn).
type RunResult = "Victory" | "Defeat" | "Complete" | "Escaped" | "Fallen"
type PendingReward = {
	Result: RunResult,
	Gold: number,
	Chests: { [string]: number },
	ChestCount: number,
	Multiplier: number,
	Time: number,
	Level: number,
	Wave: number?,
}
local defeatToken = 0
local defeatPhase: "Window" | "Result" | nil = nil
local defeatLeft = 0 -- sn; aşamanın kalan süresi
local revivePrompts: { [Player]: number } = {} -- satın alma penceresi açık: os.clock() cinsinden sınır
local pendingRewards: { [Player]: PendingReward } = {} -- "Result" aşamasında gösterilen, yazılmamış ödül

-- resumed: biri dirildi ve run sürüyor (istemci yenilgi ekranını kapatır: "DefeatResumed" sayacı).
local function clearDefeatTimer(resumed: boolean?)
	defeatToken += 1
	if defeatPhase == "Result" then
		SwarmService:SetPaused(false)
		if resumed then
			ReplicatedStorage:SetAttribute("DefeatResumed", (ReplicatedStorage:GetAttribute("DefeatResumed") or 0) + 1)
		end
	end
	defeatPhase = nil
	table.clear(pendingRewards)
	ReplicatedStorage:SetAttribute("DefeatPhase", nil)
	ReplicatedStorage:SetAttribute("DefeatAt", nil)
	ReplicatedStorage:SetAttribute("DefeatHeld", nil)
end

-- Ölü bir oyuncunun diriltme taşı satın alma penceresi açık mı (yenilgi saati durur).
local function revivePromptOpen(): boolean
	local now = os.clock()
	for player, untilTime in revivePrompts do
		if now < untilTime and player.Parent == Players and player:GetAttribute("OutOfRun") == true then
			return true
		end
	end
	return false
end

local function publishDefeat(held: boolean)
	ReplicatedStorage:SetAttribute("DefeatPhase", defeatPhase)
	if held then
		ReplicatedStorage:SetAttribute("DefeatAt", nil)
		ReplicatedStorage:SetAttribute("DefeatHeld", math.max(math.ceil(defeatLeft), 0))
	else
		ReplicatedStorage:SetAttribute("DefeatHeld", nil)
		ReplicatedStorage:SetAttribute("DefeatAt", workspace:GetServerTimeNow() + defeatLeft)
	end
end

-- Aşamanın saatini başlatır; süre biterse onExpire (saat iptal edildiyse çağrılmaz).
local function runDefeatClock(phase: "Window" | "Result", seconds: number, onExpire: () -> ())
	defeatToken += 1
	local token = defeatToken
	defeatPhase = phase
	defeatLeft = seconds
	local held = revivePromptOpen()
	publishDefeat(held)
	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(0.1)
			if token ~= defeatToken then
				return
			end
			local now = os.clock()
			local nowHeld = revivePromptOpen()
			if not nowHeld then
				defeatLeft -= now - last
			end
			last = now
			if nowHeld ~= held then
				held = nowHeld
				publishDefeat(held)
			end
			if defeatLeft <= 0 then
				onExpire()
				return
			end
		end
	end)
end

-- Run arenasındaki doğma noktası (Config/Lobby RunSpawnName). Sadece run başında ve dirilmede aranır.
local function findRunSpawn(): BasePart?
	local fromMap = MapService:GetRunSpawn()
	if fromMap and fromMap.Parent then
		return fromMap
	end
	local spawnPart = workspace:FindFirstChild(SETTINGS.RunSpawnName, true)
	return if spawnPart and spawnPart:IsA("BasePart") then spawnPart else nil
end

-- Kalkan: hasarı SwarmService keser (oyuncuya bağlı), ForceField sadece görünen balon.
local function shield(player: Player, character: Model, duration: number)
	SwarmService:Shield(player, duration)
	local field = Instance.new("ForceField")
	field.Visible = true
	field.Parent = character
	task.delay(duration, function()
		field:Destroy()
	end)
end

-- Oyuncuyu arenaya koyar; oyuncular yan yana dizilir. Harita yoksa eski yer (dünya merkezi).
-- StreamingEnabled: önce hedefin çevresi oyuncuya yüklenir (yoksa telefonda zemin gelmeden
-- karakter yerinde donar), oyuncu da kısa süre hasar almaz.
local recovering: { [Player]: boolean } = {} -- arenaya konuyor (düşme kontrolü bu sırada bakmaz)

local function placeInArena(player: Player, index: number)
	local character = player.Character
	if character == nil then
		return
	end
	local spawnPart = findRunSpawn()
	local offset = (index - 1) * 4 - 6
	local target = if spawnPart
		then CFrame.new(spawnPart.Position + Vector3.new(offset, spawnPart.Size.Y / 2 + 3, 0))
		else CFrame.new(offset, 4, 0)
	pcall(function()
		player:RequestStreamAroundAsync(target.Position, SETTINGS.SpawnShieldTime)
	end)
	-- Beklerken karakter yenilenmiş olabilir (Roblox'un kendi yüklemesi): güncel karakteri taşı.
	local current = player.Character
	if current == nil or current.Parent == nil then
		return
	end
	shield(player, current, SETTINGS.SpawnShieldTime)
	current:SetAttribute("SwarmPlaced", true)
	SecurityService:AllowTeleport(player, target.Position)
	current:PivotTo(target)
	-- İstemci (RunController) zemin yüklenene kadar karakteri sabit tutar: zeminden geçip düşmesin.
	current:SetAttribute("SwarmArrive", nil) -- aynı hedef tekrar yazılınca da istemci haber alsın
	current:SetAttribute("SwarmArrive", target.Position)
end

local function moveToArena(player: Player, index: number)
	if recovering[player] then
		return
	end
	recovering[player] = true
	local ok, err = pcall(placeInArena, player, index)
	recovering[player] = nil
	if not ok then
		warn(`[Match] {player.Name} arenaya konamadı: {err}`)
	end
end

-- Doğma noktaları: run sunucusunda sadece haritanın PlayerSpawn'ı açık (Roblox karakteri doğrudan
-- arenada, akışla yüklenmiş zeminde doğurur); lobide o kapalı, diğerleri açık. Önceden run'da
-- karakter 600 stud aşağıdaki lobi doğma noktasında doğuyor, sonra yukarı taşınıyordu.
function setSpawns(run: boolean)
	local runSpawn = findRunSpawn()
	for _, object in workspace:GetDescendants() do
		if object:IsA("SpawnLocation") then
			object.Enabled = if run then object == runSpawn else object ~= runSpawn
		end
	end
	if run and runSpawn and not runSpawn:IsA("SpawnLocation") then
		warn(`[Match] {runSpawn:GetFullName()} SpawnLocation değil; oyuncular lobi doğma noktasından taşınır`)
		for _, object in workspace:GetDescendants() do
			if object:IsA("SpawnLocation") then
				object.Enabled = true
			end
		end
	end
end

-- Run'da zeminden geçip düşen oyuncu arenaya geri konur (son güvenlik ağı).
local fallCheckAt = 0
local function recoverFallen()
	local now = os.clock()
	if now < fallCheckAt then
		return
	end
	fallCheckAt = now + 0.5
	local spawnPart = findRunSpawn()
	if spawnPart == nil then
		return
	end
	local floor = spawnPart.Position.Y - SETTINGS.FallRecoverDepth
	for i, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if
			root
			and root:IsA("BasePart")
			and root.Position.Y < floor
			and not recovering[player]
			and not reviving[player]
			and not leaving[player]
			and player:GetAttribute("OutOfRun") ~= true
		then
			warn(
				`[Match] {player.Name} haritanın altına düştü (y {math.floor(root.Position.Y)}), arenaya alınıyor`
			)
			task.spawn(moveToArena, player, i)
		end
	end
end

-- Run sürerken kodun yerleştirmediği karakter (ör. run başlarken Roblox'un otomatik yüklediği
-- ikinci karakter lobinin doğma noktasına düşer) arenaya alınır. Arenaya koyan ve diriltme
-- karaktere "SwarmPlaced" niteliği yazar.
local function watchSpawn(player: Player)
	player.CharacterAdded:Connect(function(character)
		task.delay(1, function()
			if
				not SwarmService.Running
				or ended
				or reviving[player]
				or finished[player]
				or player:GetAttribute("OutOfRun") == true
				or player.Character ~= character
				or character:GetAttribute("SwarmPlaced") == true
			then
				return
			end
			warn(`[Match] {player.Name} arenanın dışında doğdu, arenaya alınıyor`)
			moveToArena(player, table.find(Players:GetPlayers(), player) or 1)
		end)
	end)
end

local exitPrompt: ProximityPrompt? = nil -- çıkış portalının "Çık" istemi (E)

local function hidePortal()
	if exitPrompt then
		exitPrompt.Enabled = false
	end
	local current = portal
	if current then
		if current.Name == ENDLESS.PortalName and current:GetAttribute("SwarmPlaceholder") == nil then
			current.Transparency = 1
		else
			current.Parent = nil
		end
	end
end

-- Endless Night x2 hız: portaldan çıkmamış oyuncuların en az FastVoteRatio kadarı isterse dalga saati
-- FastSpeed kat akar. Oy, oyuncu çıkınca / ayrılınca ve her dalgada yeniden sayılır.
-- HUD için: ReplicatedStorage "EndlessSpeed", "EndlessSpeedVotes", "EndlessSpeedNeeded";
-- oyuncunun kendi oyu "EndlessSpeedVote" niteliği.
local function updateSpeed()
	if not endless then
		return
	end
	local eligible, votes = 0, 0
	for _, player in Players:GetPlayers() do
		if not finished[player] then
			eligible += 1
			if speedVotes[player] then
				votes += 1
			end
		end
	end
	local needed = math.max(math.ceil(eligible * ENDLESS.FastVoteRatio - 1e-6), 1)
	local speed = if votes >= needed then ENDLESS.FastSpeed else 1
	local previous = ReplicatedStorage:GetAttribute("EndlessSpeed")
	if previous ~= nil and previous ~= speed then
		for _, player in Players:GetPlayers() do
			Remotes.Notice:FireClient(
				player,
				if speed > 1 then "UI.Notice.EndlessFastOn" else "UI.Notice.EndlessFastOff",
				speed
			)
		end
	end
	SwarmService:SetWaveSpeed(speed)
	ReplicatedStorage:SetAttribute("EndlessSpeed", speed)
	ReplicatedStorage:SetAttribute("EndlessSpeedVotes", votes)
	ReplicatedStorage:SetAttribute("EndlessSpeedNeeded", needed)
end

local function resetEndless()
	endless = false
	endlessWave = 0
	checkpoints = 0
	table.clear(snapshots)
	table.clear(finished)
	table.clear(speedVotes)
	SwarmService:SetWaveSpeed(1)
	ReplicatedStorage:SetAttribute("EndlessSpeed", nil)
	ReplicatedStorage:SetAttribute("EndlessSpeedVotes", nil)
	ReplicatedStorage:SetAttribute("EndlessSpeedNeeded", nil)
	table.clear(unlockedFor)
	hidePortal()
	ReplicatedStorage:SetAttribute("EndlessWave", nil)
	ReplicatedStorage:SetAttribute("EndlessMultiplier", nil)
	ReplicatedStorage:SetAttribute("EndlessCheckpointIn", nil)
	for _, player in Players:GetPlayers() do
		player:SetAttribute("Escaped", nil)
		player:SetAttribute("EndlessSpeedVote", nil)
	end
end

local runEndedCallbacks: { (player: Player, result: string, time: number, kills: number) -> () } = {}

-- Run bitince her oyuncu için çağrılır (ödüller profile yazıldıktan sonra; ör. günlük görevler).
-- Oyuncunun Endless Night'ı bitince (portaldan çıktı ya da düştü): ulaştığı dalga.
local endlessEndedCallbacks: { (player: Player, wave: number) -> () } = {}
function MatchService.OnEndlessEnded(_self: typeof(MatchService), callback: (player: Player, wave: number) -> ())
	table.insert(endlessEndedCallbacks, callback)
end

function MatchService.OnRunEnded(
	_self: typeof(MatchService),
	callback: (player: Player, result: string, time: number, kills: number) -> ()
)
	table.insert(runEndedCallbacks, callback)
end

local firstRunLimit: number? = nil -- rehberin kısa ilk run'ı: bu sn'de "Complete" ile biter

local function startRun()
	waitToken += 1
	clearDefeatTimer()
	publish(false)
	if not SwarmService.Running and not starting then
		starting = true
		difficulty = resolveDifficulty() -- profiller yüklenene kadar bekleyebilir
		starting = false
		if SwarmService.Running or #Players:GetPlayers() == 0 then
			return
		end
		SwarmService:SetDifficulty(difficulty)
		ReplicatedStorage:SetAttribute("Difficulty", difficulty.Id)
		activateMap()
		print(`[Match] Zorluk: {difficulty.Id}, harita: {map.Id}`)
		ended = false
		kills = 0
		ledger:Clear()
		resetEndless()
		roundsDone = 0
		table.clear(firstRoundDone)
		for _, player in Players:GetPlayers() do
			player:SetAttribute("RunGold", 0)
		end
		runId = HttpService:GenerateGUID(false)
		table.clear(runFunnelStep)
		for _, player in Players:GetPlayers() do
			runStep(player, Analytics.RunStep.Started)
			local data = DataService:GetData(player)
			if data then
				Analytics.OnboardingStep(player, data, Analytics.Onboarding.FirstRun)
			end
		end
		-- Run'da ölen yeniden doğmaz (izleyici olur); karakteri diriltme yükler.
		Players.CharacterAutoLoads = false
		-- Herkes arenaya. Henüz karakteri yüklenmemiş (yeni katılmış) oyuncular otomatik
		-- yüklenmeyecek: elle yükle, sonra arenaya koy.
		for i, player in Players:GetPlayers() do
			if player.Character == nil then
				task.spawn(function()
					player:LoadCharacter()
					moveToArena(player, i)
				end)
			else
				task.spawn(moveToArena, player, i)
			end
		end
		-- Grubun hepsi rehberin ilk run'ındaysa run kısa tutulur (Config/Onboarding FirstRunTime).
		firstRunLimit = Config.Onboarding.FirstRunTime
		for _, player in Players:GetPlayers() do
			local data = DataService:GetData(player)
			if data == nil or data.TutorialStep > Onboarding.Steps.Run then
				firstRunLimit = nil
			end
		end
		SwarmService:StartRun(map.WaveSet)
	end
end

-- Henüz lobiye gitmeyen oyuncular ("Lobiye dön"e basan ya da portaldan çıkan zaten gidiyor;
-- onları yeniden istemek tüm isteği "already in progress" ile düşürür).
local function stayingPlayers(): { Player }
	local list = {}
	for _, player in Players:GetPlayers() do
		if not leaving[player] then
			table.insert(list, player)
		end
	end
	return list
end

-- Lobiye dönüş: kalan oyuncular tek TeleportAsync ile aynı genel lobi sunucusuna gider.
local function returnToLobby()
	local players = stayingPlayers()
	if #players == 0 then
		return
	end
	if RunService:IsStudio() then
		print("[Match] Studio: teleport yok, sunucu lobiye dönüyor")
		Players.CharacterAutoLoads = true
		mapReady = false
		setSpawns(false)
		MapService:Deactivate()
		ServerRole.Set("Lobby")
		for _, player in players do
			task.spawn(function()
				player:LoadCharacter()
			end)
		end
		return
	end
	for _, player in players do
		leaving[player] = true
	end
	for attempt = 1, SETTINGS.TeleportRetries + 1 do
		local ok, err = pcall(function()
			TeleportService:TeleportAsync(game.PlaceId, players)
		end)
		if ok then
			return
		end
		warn(`[Match] Lobiye dönüş başarısız (deneme {attempt}): {err}`)
		task.wait(2 ^ attempt)
		-- Hâlâ sunucuda olanlarla tekrar dene.
		local still = {}
		for _, player in players do
			if player.Parent == Players then
				table.insert(still, player)
			end
		end
		players = still
		if #players == 0 then
			return
		end
	end
end

-- Tek oyuncuyu lobiye gönderir ("Lobiye dön" ya da Endless Night portalı). Studio'da teleport yok:
-- herkes istediyse sunucu lobiye döner.
local function sendHome(player: Player)
	if leaving[player] or player.Parent ~= Players then
		return
	end
	leaving[player] = true
	if RunService:IsStudio() then
		if #stayingPlayers() == 0 then
			table.clear(leaving) -- Studio dönüşü herkesi kapsar
			returnToLobby()
		end
		return
	end
	task.spawn(function()
		for attempt = 1, SETTINGS.TeleportRetries + 1 do
			local ok, err = pcall(function()
				TeleportService:TeleportAsync(game.PlaceId, { player })
			end)
			if ok or player.Parent ~= Players then
				return
			end
			warn(`[Match] {player.Name} lobiye gönderilemedi (deneme {attempt}): {err}`)
			task.wait(2 ^ attempt)
		end
		leaving[player] = nil -- olmadı: toplu dönüşe kalsın
	end)
end

-- Tamamlanan raundların chest puanını o an run'da olanlara yazar.
local function creditRounds()
	local done = math.floor(SwarmService:GetRunTime() / Config.Chests.RoundLength)
	while roundsDone < done do
		roundsDone += 1
		table.clear(recipients)
		for _, player in Players:GetPlayers() do
			if SwarmService:IsInRun(player) then
				table.insert(recipients, player)
				firstRoundDone[player] = true
			end
		end
		ledger:Credit("Chests", Config.Chests.Sources.Round, recipients)
	end
end

-- Bir oyuncunun run ödülünü profile yazar ve sonuç ekranını gönderir. rewards: defterdeki ham
-- miktarlar (Gold, Chests puanı); multiplier: Endless Night çarpanı (normal run'da 1).
-- endRun'da StopRun'dan önce okunan GoldGain (oyuncu başına), grantRewards tüketir.
local goldGainAtEnd: { [Player]: number } = {}
-- Bu sunucuda Roblox arkadaşı da olan oyuncular (pasif ağaç "Arkadaş Bonusu"; katılınca bir kez bakılır).
local friendInRun: { [Player]: boolean } = {}

local function checkFriends(player: Player)
	for _, other in Players:GetPlayers() do
		if other ~= player and not (friendInRun[player] and friendInRun[other]) then
			local ok, friends = pcall(function()
				return player:IsFriendsWith(other.UserId)
			end)
			if ok and friends and player.Parent and other.Parent then
				friendInRun[player] = true
				friendInRun[other] = true
			end
		end
	end
end

-- Ödülü hesaplar (altın, chest'ler zarla) ama yazmaz: commitRewards yazar. Yenilgi ekranında önceden
-- hesaplanıp gösterilir; dirilen olursa atılır.
local function rollRewards(
	player: Player,
	result: RunResult,
	rewards: { [string]: number },
	multiplier: number,
	time: number,
	level: number,
	wave: number?
): PendingReward
	-- VIP Game Pass'i run altınına oran ekler (ShopService "PassGoldBonus" niteliği).
	local passBonus = tonumber(player:GetAttribute("PassGoldBonus")) or 0
	-- GoldGain statı (pasif kart): run sonu altınına oran ekler.
	-- Run bitince kart statları silinir; endRun bonusu StopRun'dan önce saklar.
	local goldGain = math.max(goldGainAtEnd[player] or SwarmService.Context.GetStats(player).GoldGain or 0, -1)
	goldGainAtEnd[player] = nil
	local data = DataService:GetData(player)
	local treeNodes: { string } = if data then data.TreeNodes else {}
	-- Pasif ağaç "Arkadaş Bonusu": run'da Roblox arkadaşı varsa run altınına oran.
	local friendBonus = if friendInRun[player] then Tree.Perk(treeNodes, "FriendGoldBonus") else 0
	local gold = math.floor(
		(rewards.Gold or 0) * multiplier * difficulty.Gold * (1 + passBonus) * (1 + goldGain) * (1 + friendBonus) + 0.5
	)
	local chestCount = Chests.Count((rewards.Chests or 0) * multiplier, difficulty.Chests)
	-- Pasif ağaç "Ganimet": run sonunda +1 chest ihtimali.
	if chestRandom:NextNumber() < Tree.Perk(treeNodes, "BonusChestChance") then
		chestCount += 1
	end
	local chests: { [string]: number } = {}
	for _ = 1, chestCount do
		local id = Chests.Roll(chestRandom)
		chests[id] = (chests[id] or 0) + 1
	end
	-- İlk raundu tamamlayamayan da en az 1 chest alır (sadece ilk raund için).
	if not firstRoundDone[player] then
		local id = Config.Chests.FirstRoundChest
		chests[id] = (chests[id] or 0) + 1
		chestCount += 1
	end
	-- Yeni oyuncu rehberinin ilk run'ı: ne olursa olsun en az 1 chest, sonra "chest aç" adımı.
	local firstRun = data ~= nil and data.TutorialStep <= Onboarding.Steps.Run
	if firstRun and chestCount == 0 then
		local id = Config.Onboarding.FirstRunChest
		chests[id] = (chests[id] or 0) + 1
		chestCount += 1
	end
	return {
		Result = result,
		Gold = gold,
		Chests = chests,
		ChestCount = chestCount,
		Multiplier = multiplier,
		Time = time,
		Level = level,
		Wave = wave,
	}
end

local function summaryOf(player: Player, reward: PendingReward, unlocked: string?, returnIn: number): Types.RunSummary
	return {
		Result = reward.Result,
		Time = reward.Time,
		Kills = kills,
		Level = reward.Level,
		Gold = reward.Gold,
		ReturnIn = returnIn,
		Difficulty = difficulty.Id,
		Map = map.Id,
		Unlocked = unlocked or unlockedFor[player],
		Chests = reward.Chests,
		EndlessWave = reward.Wave,
		Multiplier = if reward.Wave then reward.Multiplier else nil,
	}
end

-- Hesaplanmış ödülü profile yazar ve sonuç ekranını gönderir.
local function commitRewards(player: Player, reward: PendingReward, returnIn: number)
	local result, gold, chests, chestCount = reward.Result, reward.Gold, reward.Chests, reward.ChestCount
	local time, wave, multiplier = reward.Time, reward.Wave, reward.Multiplier
	local data = DataService:GetData(player)
	local firstRun = data ~= nil and data.TutorialStep <= Onboarding.Steps.Run
	local unlocked: string? = nil
	if result == "Victory" then
		runStep(player, Analytics.RunStep.Victory)
	end
	Analytics.Custom(
		player,
		"RunEnded",
		math.floor(time),
		Analytics.Fields(`Result - {result}`, `Difficulty - {difficulty.Id}`, `Players - {#Players:GetPlayers()}`)
	)
	if wave then
		for _, callback in endlessEndedCallbacks do
			task.spawn(callback, player, wave)
		end
		Analytics.Custom(
			player,
			"EndlessEnded",
			wave,
			Analytics.Fields(`Result - {result}`, `Difficulty - {difficulty.Id}`, `Multiplier - {multiplier}`)
		)
	end
	if data then
		data.Gold += gold
		for id, count in chests do
			data.Chests[id] = (data.Chests[id] or 0) + count
		end
		DataService:PublishCurrency(player)
		Analytics.GoldSource(
			player,
			gold,
			data.Gold,
			"RunReward",
			Analytics.Fields(`Result - {result}`, `Difficulty - {difficulty.Id}`)
		)
		Analytics.OnboardingStep(player, data, Analytics.Onboarding.FirstRunEnded)
		if firstRun then
			data.TutorialStep = Onboarding.Steps.Chest
			Analytics.Custom(player, "TutorialStep", Onboarding.Steps.Chest, Analytics.Fields("Step - Chest"))
		end
		Analytics.Custom(
			player,
			"ChestsEarned",
			chestCount,
			Analytics.Fields(`Result - {result}`, `Difficulty - {difficulty.Id}`)
		)
		if result == "Victory" and not table.find(data.ClearedDifficulties, difficulty.Id) then
			table.insert(data.ClearedDifficulties, difficulty.Id)
			-- Sıradaki mod bu zaferle yeni açıldıysa sonuç ekranında söylenir.
			local nextId = Difficulty.NextOf(difficulty.Id)
			if nextId and table.find(data.ClearedDifficulties, nextId) == nil then
				unlocked = nextId
			end
		end
	else
		warn(`[Match] {player.Name} profili yüklü değil, {gold} altın ve {chestCount} chest yazılamadı`)
	end
	local summary = summaryOf(player, reward, unlocked, returnIn)
	Remotes.RunEnded:FireClient(player, summary)
	for _, callback in runEndedCallbacks do
		task.spawn(callback, player, result, time, kills)
	end
end

local function grantRewards(
	player: Player,
	result: RunResult,
	rewards: { [string]: number },
	multiplier: number,
	time: number,
	level: number,
	wave: number?
)
	commitRewards(
		player,
		rollRewards(player, result, rewards, multiplier, time, level, wave),
		SETTINGS.ResultScreenTime
	)
end

local function currentLevel(): number
	local runState = ReplicatedStorage:FindFirstChild("RunState")
	local level = runState and runState:GetAttribute("Level")
	return if type(level) == "number" then level else 1
end

-- Oyuncunun run sonu ödülü (yazılmadan). Endless Night'ta düşen: son checkpoint'teki ödül, o
-- checkpoint'in çarpanıyla; normal run'da defterdeki her şey.
local function rollEnd(player: Player, result: RunResult, time: number, level: number): PendingReward
	if endless then
		local snap = snapshots[player] or { Gold = 0, Chests = 0, Multiplier = 1, Wave = 0 }
		return rollRewards(
			player,
			"Fallen",
			{ Gold = snap.Gold, Chests = snap.Chests },
			snap.Multiplier,
			time,
			level,
			endlessWave
		)
	end
	return rollRewards(
		player,
		result,
		{ Gold = ledger:Get(player, "Gold"), Chests = ledger:Get(player, "Chests") },
		1,
		time,
		level,
		nil
	)
end

local function endRun(result: "Victory" | "Defeat" | "Complete")
	if ended or not SwarmService.Running then
		return
	end
	-- Yenilgi ekranı zaten gösterildiyse: oradaki ödül yazılır ve beklemeden lobiye dönülür.
	local fromDefeatScreen = defeatPhase == "Result"
	local pending = table.clone(pendingRewards)
	clearDefeatTimer()
	creditRounds() -- run tam raund sınırında bittiyse o raund da sayılır
	ended = true
	local time = SwarmService:GetRunTime()
	local level = currentLevel()
	-- GoldGain kart statıdır ve StopRun kart statlarını siler: ödülden önce sakla.
	for _, player in Players:GetPlayers() do
		goldGainAtEnd[player] = SwarmService.Context.GetStats(player).GoldGain or 0
	end
	-- Ödüller StopRun'dan önce hesaplanır (kart statları o an duruyor).
	local rewards: { [Player]: PendingReward } = {}
	for _, player in Players:GetPlayers() do
		if not finished[player] then -- portaldan çıktı, ödülünü aldı
			rewards[player] = pending[player] or rollEnd(player, result, time, level)
		end
	end
	SwarmService:StopRun()
	print(`[Match] Run bitti: {result}, {math.floor(time)} sn, {kills} öldürme`)

	local returnIn = if fromDefeatScreen then 0 else SETTINGS.ResultScreenTime
	for player, reward in rewards do
		ledger:Remove(player)
		commitRewards(player, reward, returnIn)
	end
	hidePortal()
	task.delay(returnIn, function()
		if ServerRole.Get() == "Run" then -- Studio'da herkes "Lobiye dön"e bastıysa zaten döndü
			returnToLobby()
		end
	end)
end

-- Yenilgi ekranı ("Result" aşaması): run durur, her oyuncunun ödülü hesaplanıp gösterilir.
local function startDefeatScreen()
	if ended or not SwarmService.Running then
		return
	end
	creditRounds()
	SwarmService:SetPaused(true)
	local time = SwarmService:GetRunTime()
	local level = currentLevel()
	table.clear(pendingRewards)
	for _, player in Players:GetPlayers() do
		if not finished[player] then
			local reward = rollEnd(player, "Defeat", time, level)
			pendingRewards[player] = reward
			local summary = summaryOf(player, reward, nil, SETTINGS.ResultScreenTime)
			summary.Pending = true
			Remotes.RunEnded:FireClient(player, summary)
		end
	end
	print("[Match] Takım düştü: yenilgi ekranı, diriltme bekleniyor")
	runDefeatClock("Result", SETTINGS.ResultScreenTime, function()
		endRun("Defeat")
	end)
end

-- Yenilgi ekranında "Lobiye dön": oyuncunun gösterilen ödülü yazılır, lobiye döner. Kimse kalmadıysa run biter.
local function leaveDefeatScreen(player: Player)
	local reward = pendingRewards[player]
	if reward == nil or ended then
		return
	end
	pendingRewards[player] = nil
	finished[player] = true
	ledger:Remove(player)
	commitRewards(player, reward, 0)
	if next(pendingRewards) == nil then
		endRun("Defeat")
	end
	sendHome(player)
end

-- Endless Night ---------------------------------------------------------------------------
local function snapshot(player: Player)
	snapshots[player] = {
		Gold = ledger:Get(player, "Gold"),
		Chests = ledger:Get(player, "Chests"),
		Multiplier = endlessMultiplier(),
		Wave = endlessWave,
	}
end

local function notifyAll(key: string, ...: any)
	for _, player in Players:GetPlayers() do
		Remotes.Notice:FireClient(player, key, ...)
	end
end

-- Çıkış portalı: haritada ExitPortal varsa o görünür olur; yoksa arenanın doğma noktasına göre bir
-- yer tutucu (run başına bir kez yaratılır, sonra yeniden kullanılır).
local function placePortal()
	local found = workspace:FindFirstChild(ENDLESS.PortalName, true)
	if found and found:IsA("BasePart") and found:GetAttribute("SwarmPlaceholder") == nil then
		if portal ~= found then
			portalTransparency = found.Transparency
		end
		portal = found
		found.Transparency = portalTransparency
		return
	end
	local current = portal
	if current == nil then
		local part = Instance.new("Part")
		part.Name = ENDLESS.PortalName
		part:SetAttribute("SwarmPlaceholder", true)
		part.Shape = Enum.PartType.Cylinder
		part.Size = Vector3.new(0.6, ENDLESS.PortalRadius * 2, ENDLESS.PortalRadius * 2)
		part.Material = Enum.Material.Neon
		part.Color = Color3.fromRGB(150, 90, 255)
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		local light = Instance.new("PointLight")
		light.Color = part.Color
		light.Range = 16
		light.Parent = part
		current = part
		portal = part
	end
	local spawnPart = findRunSpawn()
	local base = if spawnPart
		then spawnPart.Position + Vector3.new(0, spawnPart.Size.Y / 2, 0)
		else Vector3.new(0, 0.5, 0)
	local part = current :: BasePart
	part.CFrame = CFrame.new(base + ENDLESS.PortalOffset + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	part.Parent = workspace
end

local onExitPrompt: (player: Player) -> () -- aşağıda tanımlı (escape'i kullanır)

-- Portal açılır ve "Çık" istemi (E) görünür. Değmek çıkarmaz: oyuncu yanına gelip basar.
local function openPortal()
	placePortal()
	local current = portal
	if current == nil then
		return
	end
	local prompt = exitPrompt
	if prompt == nil or prompt.Parent ~= current then
		if prompt then
			prompt:Destroy()
		end
		local created = Instance.new("ProximityPrompt")
		created.Name = "ExitPrompt"
		created.RequiresLineOfSight = false
		created.MaxActivationDistance = ENDLESS.PortalRadius + 4
		created.HoldDuration = ENDLESS.PortalPromptHold
		created.ActionText = Text.GetIn("en", "UI.Endless.PortalLeave")
		created.ObjectText = Text.GetIn("en", "UI.Endless.PortalName")
		created:SetAttribute("ActionKey", "UI.Endless.PortalLeave")
		created:SetAttribute("ObjectKey", "UI.Endless.PortalName")
		created.Triggered:Connect(function(player)
			onExitPrompt(player)
		end)
		created.Parent = current
		exitPrompt = created
		prompt = created
	end
	(prompt :: ProximityPrompt).Enabled = true
end

local function applyEndlessWave()
	local n = endlessWave - 1
	SwarmService:SetEndlessScale(
		1 + ENDLESS.HealthPerWave * n,
		1 + ENDLESS.DamagePerWave * n,
		1 + ENDLESS.SpawnRatePerWave * n
	)
	ReplicatedStorage:SetAttribute("EndlessWave", endlessWave)
	ReplicatedStorage:SetAttribute("EndlessMultiplier", endlessMultiplier())
	ReplicatedStorage:SetAttribute("EndlessCheckpointIn", ENDLESS.CheckpointEvery - n % ENDLESS.CheckpointEvery)
end

-- Ana boss yenildi: mod bitirilmiş sayılır, sonsuz dalgalar ve çıkış portalı başlar.
local function startEndless()
	endless = true
	endlessWave = 1
	checkpoints = 0
	local nextId = Difficulty.NextOf(difficulty.Id)
	for _, player in Players:GetPlayers() do
		runStep(player, Analytics.RunStep.Victory)
		local data = DataService:GetData(player)
		if data and not table.find(data.ClearedDifficulties, difficulty.Id) then
			table.insert(data.ClearedDifficulties, difficulty.Id)
			if nextId and table.find(data.ClearedDifficulties, nextId) == nil then
				unlockedFor[player] = nextId
			end
		end
		snapshot(player) -- checkpoint 0: ana boss anındaki ödül
	end
	SwarmService:StartWaveSet(map.EndlessWaveSet or ENDLESS.WaveSet)
	SwarmService:SetXpScale(ENDLESS.XpScale)
	applyEndlessWave()
	updateSpeed()
	openPortal()
	notifyAll("UI.Notice.EndlessStart")
	print("[Match] Endless Night başladı")
end

-- Portala ölmeden giren oyuncu: o ana kadarki her şey, güncel çarpanla.
local function escape(player: Player)
	if finished[player] or not SwarmService:IsInRun(player) then
		return
	end
	finished[player] = true
	local rewards = ledger:Take(player)
	SwarmService:Withdraw(player)
	player:SetAttribute("Escaped", true)
	local character = player.Character
	if character then
		character:Destroy()
	end
	print(`[Match] {player.Name} Endless Night'tan çıktı: dalga {endlessWave}, x{endlessMultiplier()}`)
	grantRewards(
		player,
		"Escaped",
		rewards,
		endlessMultiplier(),
		SwarmService:GetRunTime(),
		currentLevel(),
		endlessWave
	)
	-- Takım sürerken çıkan oyuncu tek başına lobiye döner (ya da "Lobiye dön"e basınca hemen).
	if not RunService:IsStudio() then
		task.delay(SETTINGS.ResultScreenTime, sendHome, player)
	end
	task.defer(checkDefeat)
end

local function stepEndless()
	-- Dalga saati Endless Night başında 0'dan başlar; x2 hız açıkken iki kat akar.
	local wave = math.floor(SwarmService:GetWaveTime() / ENDLESS.WaveLength) + 1
	if wave ~= endlessWave then
		endlessWave = wave
		local reached = (wave - 1) // ENDLESS.CheckpointEvery
		if reached > checkpoints then
			checkpoints = reached
			for _, player in Players:GetPlayers() do
				if SwarmService:IsInRun(player) then
					snapshot(player)
				end
				publishRunGold(player)
			end
			notifyAll("UI.Notice.EndlessCheckpoint", wave - 1, endlessMultiplier())
		else
			-- Çarpan her dalgada artar: gösterilen run altını güncellenir.
			for _, player in Players:GetPlayers() do
				publishRunGold(player)
			end
		end
		applyEndlessWave()
	end
end

-- "Çık"a basıldı (ProximityPrompt.Triggered sunucuda gelir); yine de durum ve mesafe kontrol edilir.
function onExitPrompt(player: Player)
	local current = portal
	if not endless or ended or current == nil or finished[player] then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return
	end
	local offset = root.Position - current.Position
	if Vector2.new(offset.X, offset.Z).Magnitude <= ENDLESS.PortalRadius + 8 and math.abs(offset.Y) < 16 then
		escape(player)
	end
end

local function onMobKilled(mob: Types.Mob)
	if ended then
		return
	end
	kills += 1
	table.clear(recipients)
	for _, player in Players:GetPlayers() do
		if SwarmService:IsInRun(player) then
			table.insert(recipients, player)
		end
	end
	local goldDrop = Config.Units[mob.TypeId].GoldDrop * (if endless then ENDLESS.GoldScale else 1)
	ledger:Credit("Gold", goldDrop, recipients)
	if goldDrop > 0 then
		for _, player in recipients do
			publishRunGold(player)
		end
	end
	local boss = Config.Bosses[mob.TypeId]
	if boss then
		local sources = Config.Chests.Sources
		ledger:Credit("Chests", if boss.Kind == "MainBoss" then sources.MainBoss else sources.MidBoss, recipients)
	end
	if boss and boss.Kind == "MainBoss" and not endless then
		if ENDLESS.Enabled then
			startEndless()
		else
			endRun("Victory")
		end
	end
end

-- Run'da hayatta kimse kalmadıysa yenilgi.
local function anyoneInRun(): boolean
	for _, player in Players:GetPlayers() do
		if SwarmService:IsInRun(player) then
			return true
		end
	end
	return false
end

checkDefeat = function()
	if ended or not SwarmService.Running then
		return
	end
	updateSpeed() -- çıkan / ayrılan oyuncu oy sayısını değiştirir
	-- Endless Night'ta herkes portaldan çıktıysa beklemeden biter.
	if endless and not anyoneInRun() then
		local allOut = true
		for _, player in Players:GetPlayers() do
			if not finished[player] then
				allOut = false
			end
		end
		if allOut then
			endRun("Defeat")
			return
		end
	end
	if anyoneInRun() then
		if defeatPhase ~= nil then
			clearDefeatTimer(true) -- biri dirildi: run (yenilgi ekranından da) kaldığı yerden sürer
		end
		return
	end
	-- Studio: tek kişiyle diriltmeyi denemek için yenilgi kapatılabilir.
	if RunService:IsStudio() and workspace:GetAttribute("SwarmNoDefeat") == true then
		return
	end
	if #Players:GetPlayers() == 0 or defeatPhase ~= nil then
		return
	end
	if SETTINGS.ReviveWindow <= 0 then
		startDefeatScreen()
		return
	end
	runDefeatClock("Window", SETTINGS.ReviveWindow, startDefeatScreen)
end

-- Oyuncunun run'a başladığı silah: profilde kuşandığı (sahip olduğu) silah.
local function equippedWeapon(player: Player): string?
	local data = DataService:GetData(player)
	if data and table.find(data.OwnedWeapons, data.EquippedWeapon) then
		return data.EquippedWeapon
	end
	return nil
end

local function onPlayersChanged()
	if not active then
		return
	end
	local count = #Players:GetPlayers()
	if count == 0 then
		waitToken += 1
		if SwarmService.Running then
			SwarmService:StopRun()
		end
		return
	end
	if SwarmService.Running or workspace:GetAttribute("SwarmAutoRun") == false then
		return
	end
	for _, player in Players:GetPlayers() do
		expected = math.max(expected, expectedFrom(player))
	end
	if count >= expected then
		startRun()
		return
	end
	-- İlk oyuncu: bekleme süresini başlat (bir kez).
	if ReplicatedStorage:GetAttribute("RunWaiting") ~= true then
		publish(true)
		waitToken += 1
		local token = waitToken
		task.delay(SETTINGS.RunWaitTime, function()
			if token == waitToken and #Players:GetPlayers() > 0 then
				startRun()
			end
		end)
	else
		publish(true)
	end
end

-- Run sunucusuna gelen oyuncu: karakter otomatik yüklenmez. Önce harita (TeleportData.Map) etkinleşir
-- ve doğma noktası arenaya geçer, sonra karakter doğrudan arenada doğar.
local function admit(player: Player)
	if player.Character or player.Parent == nil then
		return
	end
	if not mapReady then
		activateMap()
	end
	player:LoadCharacter()
end

local function activate()
	if active then
		return
	end
	active = true
	Players.CharacterAutoLoads = false
	for _, player in Players:GetPlayers() do
		task.spawn(admit, player)
		task.spawn(checkFriends, player)
	end
	onPlayersChanged()
end

-- Studio'daki teleport benzetimi: lobi sunucusu bu oyuncularla run'a dönüşür.
function MatchService.BeginLocalRun(
	_self: typeof(MatchService),
	players: { Player },
	difficultyId: string?,
	mapId: string?
)
	expected = #players
	requestedDifficulty = difficultyId
	requestedMap = mapId
	ServerRole.Set("Run")
	activateMap()
	for i, player in players do
		task.spawn(moveToArena, player, i)
	end
	startRun()
end

function MatchService:Init()
	publish(false)
	-- Arenadaki doğma noktası lobide oyuncu doğurmasın: run'da oyuncuları kod oraya koyar.
	local spawnPart = findRunSpawn()
	if spawnPart and spawnPart:IsA("SpawnLocation") then
		spawnPart.Enabled = false
	end
end

-- Diriltme (iş planı F3-8): oyuncuyu run'a geri alır, yaşayan bir takım arkadaşının yanında doğurur.
-- Ölen oyuncu ReviveRequest gönderir: diriltme taşı varsa biri harcanır, yoksa taşın satın alma
-- penceresi açılır (Config/Shop ReviveProduct). Taş ölüyken alınırsa makbuz işlenir işlenmez kullanılır.

-- Dirilme yeri dik ve zeminin üstünde olmalı. Düşülen yerde dirilirken çapa yerde yatan cesedin
-- kökü: dönüşü olduğu gibi kullanılırsa yeni karakter de yatık doğar ve kalkması ~2 sn sürer
-- (kalkan bu sırada biter). Sadece yatay yön alınır, yükseklik zeminden (run başındaki gibi +3).
local GROUND_PROBE = Vector3.new(0, -40, 0)

local function uprightSpot(spot: CFrame): CFrame
	local look = spot.LookVector * Vector3.new(1, 0, 1)
	if look.Magnitude < 0.1 then
		look = Vector3.new(0, 0, -1)
	end
	local position = spot.Position
	local ignore: { Instance } = {}
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(ignore, other.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(position + Vector3.new(0, 6, 0), GROUND_PROBE, params)
	if hit then
		position = Vector3.new(position.X, hit.Position.Y + 3, position.Z)
	end
	return CFrame.lookAt(position, position + look.Unit)
end

-- Dirilme yeri: takım arkadaşının (yoksa düşülen yerin) çevresinde ve haritanın mob alanında
-- aday noktalar denenir, ReviveSafeRadius içinde en az mob olan seçilir (eşitlikte en yakın moba
-- en uzak olan). Mob alanının kenarına ReviveEdgeMargin'den yakın aday atlanır, ortadan uzaklık
-- da ceza sayılır (köşede sıkışılmasın). Zemini olmayan ya da çapadan çok farklı yükseklikteki aday atlanır.
local SPOT_RAY = Vector3.new(0, -120, 0)
local SPOT_MAX_RISE = 15 -- stud; adayın zemini çapadan bu kadar yukarı/aşağı olabilir
local spotCandidates: { Vector3 } = {}

local function quietestSpot(near: Vector3): Vector3
	table.clear(spotCandidates)
	table.insert(spotCandidates, near)
	for _, radius in SETTINGS.ReviveSearchRings do
		for i = 0, 7 do
			local angle = i * math.pi / 4
			table.insert(spotCandidates, near + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius))
		end
	end
	local area = MapService:GetMobArea()
	local grid = SETTINGS.ReviveSearchGrid
	if area and grid > 1 then
		-- Kenar payının içinde kalan kısım (köşede, duvar dibinde sıkışmasın).
		local margin = Vector3.new(SETTINGS.ReviveEdgeMargin, 0, SETTINGS.ReviveEdgeMargin) * 2
		local span = Vector3.new(math.max(area.Size.X - margin.X, 0), 0, math.max(area.Size.Z - margin.Z, 0))
		for ix = 0, grid - 1 do
			for iz = 0, grid - 1 do
				local x = area.Center.X - span.X / 2 + span.X * ix / (grid - 1)
				local z = area.Center.Z - span.Z / 2 + span.Z * iz / (grid - 1)
				table.insert(spotCandidates, Vector3.new(x, near.Y, z))
			end
		end
	end

	local ignore: { Instance } = {}
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(ignore, other.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore

	local mobs, count = SwarmService:GetActiveMobs()
	local radiusSq = SETTINGS.ReviveSafeRadius * SETTINGS.ReviveSafeRadius
	-- Kenar payı kadar içeride kalmayan aday atlanır; kalanlarda ortadan uzaklık da ceza sayılır
	-- (köşe en fazla ReviveCenterWeight mob kadar kötü): kaçacak yer ortada.
	local half = if area
		then Vector3.new(
			math.max(area.Size.X / 2 - SETTINGS.ReviveEdgeMargin, 1),
			0,
			math.max(area.Size.Z / 2 - SETTINGS.ReviveEdgeMargin, 1)
		)
		else nil
	local best, bestScore, bestNearest = near, math.huge, -1
	for _, candidate in spotCandidates do
		local penalty = 0
		if area and half then
			local offset = candidate - area.Center
			if math.abs(offset.X) > half.X or math.abs(offset.Z) > half.Z then
				continue
			end
			penalty = SETTINGS.ReviveCenterWeight * math.max(math.abs(offset.X) / half.X, math.abs(offset.Z) / half.Z)
		end
		local hit = workspace:Raycast(candidate + Vector3.new(0, 60, 0), SPOT_RAY, params)
		if hit == nil or math.abs(hit.Position.Y - near.Y) > SPOT_MAX_RISE then
			continue
		end
		local inside, nearestSq = 0, math.huge
		for i = 1, count do
			local mob = mobs[i]
			if mob.Alive then
				local d = mob.Position - candidate
				local distSq = d.X * d.X + d.Z * d.Z
				if distSq < radiusSq then
					inside += 1
				end
				if distSq < nearestSq then
					nearestSq = distSq
				end
			end
		end
		local score = inside + penalty
		if score < bestScore or (score == bestScore and nearestSq > bestNearest) then
			best = Vector3.new(candidate.X, hit.Position.Y + 3, candidate.Z)
			bestScore, bestNearest = score, nearestSq
		end
	end
	return best
end

type ReviveOptions = {
	Near: Player?, -- bu oyuncunun yanında (yoksa yaşayan ilk takım arkadaşı)
	Health: number?, -- en yüksek canın oranı (yoksa tam can)
	Protection: number?, -- sn hasar almaz (yoksa ReviveShieldTime)
}

local function revive(player: Player, options: ReviveOptions?): boolean
	if
		ended
		or not SwarmService.Running
		or reviving[player]
		or finished[player]
		or player:GetAttribute("OutOfRun") ~= true
	then
		return false
	end
	local anchor: CFrame? = nil
	local near = options and options.Near
	local nearRoot = near and near.Character and near.Character:FindFirstChild("HumanoidRootPart")
	if nearRoot and nearRoot:IsA("BasePart") then
		anchor = nearRoot.CFrame
	end
	for _, other in Players:GetPlayers() do
		if anchor then
			break
		end
		local root = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
		if other ~= player and SwarmService:IsInRun(other) and root and root:IsA("BasePart") then
			anchor = root.CFrame
			break
		end
	end
	if anchor == nil then
		-- Herkes düşmüş (diriltme süresi): düştüğü yerde dirilir.
		local oldRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		anchor = if oldRoot and oldRoot:IsA("BasePart")
			then oldRoot.CFrame * CFrame.new(-4, 0, 0)
			else CFrame.new(-4, 4, 0)
		local spawnPart = findRunSpawn()
		if oldRoot == nil and spawnPart then
			anchor = CFrame.new(spawnPart.Position + Vector3.new(-4, spawnPart.Size.Y / 2 + 3, 0))
		end
	end
	reviving[player] = true
	SwarmService:Revive(player)
	player:LoadCharacter()
	local character = player.Character
	if character then
		local base = anchor * CFrame.new(4, 0, 0)
		local spot = uprightSpot(CFrame.new(quietestSpot(base.Position)) * base.Rotation)
		SecurityService:AllowTeleport(player, spot.Position)
		character:PivotTo(spot)
		shield(player, character, (options and options.Protection) or SETTINGS.ReviveShieldTime)
		character:SetAttribute("SwarmPlaced", true)
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid and options and options.Health then
			humanoid.Health = humanoid.MaxHealth * options.Health
		end
	end
	reviving[player] = nil
	revivePrompts[player] = nil
	print(`[Match] {player.Name} dirildi`)
	checkDefeat() -- bekleyen yenilgi sayacını iptal eder
	return true
end

-- Soul ultisi: en önce düşen takım arkadaşını owner'ın yanında diriltir. Swarm tick'inde çağrılır,
-- karakter yüklemesi beklediği için diriltme ayrı iş parçacığında sürer.
local function reviveTeammate(owner: Player, health: number, protection: number): "Revived" | "NoneDead" | "Solo"
	local teammates = 0
	local fallen: Player? = nil
	for _, other in Players:GetPlayers() do
		if other ~= owner and not finished[other] then
			teammates += 1
			local since = fallenAt[other]
			if
				other:GetAttribute("OutOfRun") == true
				and not reviving[other]
				and since
				and (fallen == nil or since < fallenAt[fallen])
			then
				fallen = other
			end
		end
	end
	if fallen then
		task.spawn(revive, fallen, { Near = owner, Health = health, Protection = protection })
		return "Revived"
	end
	return if teammates == 0 then "Solo" else "NoneDead"
end

-- Takım arkadaşı olmayan oyuncu düşünce: Soul ultisi varsa düştüğü yerde dirilir. Dirildiyse true.
local function selfRevive(player: Player): boolean
	if ended or not SwarmService.Running or finished[player] then
		return false
	end
	for _, other in Players:GetPlayers() do
		if other ~= player and not finished[other] then
			return false
		end
	end
	local ultimate = SwarmService:UseSelfRevive(player)
	if
		ultimate == nil
		or not revive(player, { Health = ultimate.ReviveHealth, Protection = ultimate.ReviveProtection })
	then
		return false
	end
	if ultimate.SceneTime then
		-- Yeni karakter istemciye ulaşsın.
		task.delay(0.3, function()
			if player.Parent then
				SwarmService:PlaySoulScene(player)
			end
		end)
	end
	return true
end

-- Ölü oyuncu için bir diriltme taşı harcayıp diriltir. Taş yoksa ya da diriltilemezse false.
local function useReviveStone(player: Player, source: string): boolean
	local data = DataService:GetData(player)
	if data == nil or data.ReviveStones <= 0 then
		return false
	end
	if not revive(player) then
		return false
	end
	data.ReviveStones -= 1
	Analytics.Sink(player, "ReviveStones", 1, data.ReviveStones, "Gameplay", "Revive")
	DataService:PublishCurrency(player)
	ShopService:Publish(player)
	Analytics.Custom(player, "Revived", data.ReviveStones, Analytics.Fields(`Source - {source}`))
	return true
end

-- Run'ı hemen bitirir (test ve ileride teslim olma için).
function MatchService.EndRun(_self: typeof(MatchService), result: "Victory" | "Defeat")
	endRun(result)
end

-- Test: Endless Night'ı hemen başlatır (ana boss yenilmiş gibi). Run sürmüyorsa false.
function MatchService.StartEndless(_self: typeof(MatchService)): boolean
	if ended or not SwarmService.Running or endless then
		return false
	end
	startEndless()
	return true
end

-- Test / HUD: Endless Night durumu.
function MatchService.GetEndless(_self: typeof(MatchService)): { [string]: any }
	local list = {}
	for player, snap in snapshots do
		list[player.Name] = `{snap.Gold} altın, {snap.Chests} chest puanı, x{snap.Multiplier} (dalga {snap.Wave})`
	end
	local done = {}
	for player in finished do
		table.insert(done, player.Name)
	end
	return {
		Active = endless,
		Wave = endlessWave,
		Multiplier = endlessMultiplier(),
		Snapshots = list,
		Escaped = done,
		Portal = if portal then tostring(portal.Position) else nil,
	}
end

-- Oyuncunun bu run'da şu ana kadar kazandığı altın (test ve ileride HUD için).
function MatchService.GetRunGold(_self: typeof(MatchService), player: Player): number
	return ledger:Get(player, "Gold")
end

-- Test: oyuncuyu doğrudan dirilt (taş harcamaz, yetki kontrolü yok, SwarmDebug kullanır).
function MatchService.Revive(_self: typeof(MatchService), player: Player)
	revive(player)
end

-- ReviveRequest ile aynı: taş varsa kullanır, yoksa satın alma penceresi (test de kullanır).
function MatchService.RequestRevive(_self: typeof(MatchService), player: Player): string
	if ended or not SwarmService.Running or finished[player] or player:GetAttribute("OutOfRun") ~= true then
		return "NotDead"
	end
	if useReviveStone(player, "Stone") then
		return "Revived"
	end
	local data = DataService:GetData(player)
	if data and data.ReviveStones > 0 then
		return "Failed"
	end
	if ShopService:PromptProduct(player, Config.Shop.ReviveProduct) then
		-- Pencere açıkken yenilgi saati durur (kapanınca PromptProductPurchaseFinished).
		revivePrompts[player] = os.clock() + SETTINGS.RevivePromptHold
		return "Prompted"
	end
	return "Unavailable"
end

function MatchService:Start()
	-- Run sonu ekranındaki "Lobiye dön": sadece sonucunu almış oyuncu (run bitti ya da portaldan çıktı).
	SecurityService:Guard(Remotes.ReturnToLobby, "ReturnToLobby", function(player)
		if ServerRole.Get() ~= "Run" then
			return
		end
		if pendingRewards[player] and not ended then
			leaveDefeatScreen(player) -- yenilgi ekranı: ödülünü alıp çıkar, takım hâlâ dirilebilir
			return
		end
		if not (ended or finished[player]) then
			return
		end
		sendHome(player)
	end)
	-- Endless Night x2 hız oyu: sadece boolean; portaldan çıkmış oyuncu oy veremez.
	SecurityService:Guard(Remotes.EndlessSpeedVote, "EndlessSpeedVote", function(player, wanted)
		if type(wanted) ~= "boolean" or not endless or ended or finished[player] then
			return
		end
		speedVotes[player] = if wanted then true else nil
		player:SetAttribute("EndlessSpeedVote", wanted)
		updateSpeed()
	end)
	SecurityService:Guard(Remotes.ReviveRequest, "ReviveRequest", function(player)
		MatchService:RequestRevive(player)
	end)
	-- Diriltme taşı penceresi kapandı: almadıysa yenilgi saati devam eder; aldıysa makbuz gelip
	-- dirilene kadar (en fazla ReviveReceiptWait sn) durmaya devam eder.
	local reviveProductId: number? = nil
	for _, product in Config.Shop.Products do
		if product.Key == Config.Shop.ReviveProduct then
			reviveProductId = product.ProductId
		end
	end
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId, productId, isPurchased)
		local player = Players:GetPlayerByUserId(userId)
		if player == nil or productId ~= reviveProductId or revivePrompts[player] == nil then
			return
		end
		revivePrompts[player] = if isPurchased then os.clock() + SETTINGS.ReviveReceiptWait else nil
	end)
	-- Ölüyken satın alınan taş hemen kullanılır (satın alımdan sonra 2 sn içinde dirilme).
	ShopService:OnGranted(function(player, product)
		if (product.Grant.ReviveStones or 0) > 0 then
			useReviveStone(player, "Purchase")
		end
	end)
	SwarmService:SetStartingWeaponProvider(equippedWeapon)
	SwarmService:OnMobKilled(onMobKilled)
	SwarmService:SetReviveProvider(reviveTeammate)
	SwarmService:OnPlayerOut(function(player)
		fallenAt[player] = SwarmService:GetRunTime()
		if not ended then
			local time = SwarmService:GetRunTime()
			Analytics.Custom(
				player,
				"PlayerDied",
				math.floor(time),
				Analytics.Fields(`Difficulty - {difficulty.Id}`, `Wave - {waveAt(time)}`, minuteField(time))
			)
		end
		if selfRevive(player) then
			return -- yenilgi saati hiç başlamaz
		end
		task.defer(checkDefeat)
	end)
	SwarmService:OnBossSpawned(function(bossId)
		local boss = Config.Bosses[bossId]
		local step = if boss and boss.Kind == "MainBoss" then Analytics.RunStep.MainBoss else Analytics.RunStep.MidBoss
		for _, player in Players:GetPlayers() do
			runStep(player, step)
			local data = DataService:GetData(player)
			if data then
				Analytics.OnboardingStep(player, data, Analytics.Onboarding.FirstBoss)
			end
		end
	end)
	-- İlk giriş: profil her yüklendiğinde (lobi ya da run); adım bir kez gönderilir.
	DataService:OnLoaded(function(player, data)
		Analytics.OnboardingStep(player, data, Analytics.Onboarding.Joined)
	end)
	Players.PlayerAdded:Connect(onPlayersChanged)
	Players.PlayerAdded:Connect(function(player)
		if active then
			checkFriends(player)
		end
	end)
	-- Run sürerken (yeniden) katılan oyuncunun karakteri otomatik yüklenmez: elle yükle.
	Players.PlayerAdded:Connect(function(player)
		if not active then
			return
		end
		if SwarmService.Running then
			player:LoadCharacter()
			moveToArena(player, #Players:GetPlayers())
		else
			admit(player)
		end
	end)
	RunService.Heartbeat:Connect(function()
		if active then
			recoverFallen()
		end
		if SwarmService.Running and not ended then
			creditRounds()
			if endless then
				stepEndless()
			elseif firstRunLimit and SwarmService:GetRunTime() >= firstRunLimit then
				endRun("Complete")
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		ledger:Remove(player)
		firstRoundDone[player] = nil
		snapshots[player] = nil
		finished[player] = nil
		fallenAt[player] = nil
		speedVotes[player] = nil
		leaving[player] = nil
		unlockedFor[player] = nil
		reviving[player] = nil
		recovering[player] = nil
		runFunnelStep[player] = nil
		friendInRun[player] = nil
		pendingRewards[player] = nil
		revivePrompts[player] = nil
		task.defer(onPlayersChanged)
		task.defer(checkDefeat)
	end)
	for _, player in Players:GetPlayers() do
		watchSpawn(player)
	end
	Players.PlayerAdded:Connect(watchSpawn)
	if ServerRole.Get() == "Run" then
		activate()
	end
	ServerRole.Changed:Connect(function(role)
		if role == "Run" then
			activate()
		else
			active = false -- Studio: run bitti, sunucu tekrar lobi
		end
	end)
end

return MatchService
