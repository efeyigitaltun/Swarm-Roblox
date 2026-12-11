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
--     Run durur, her oyuncuya özet gider (RunEnded), kazandığı altın profiline yazılır.
--     Ödüller kişiseldir (Core/RewardLedger): öldürülen her mob/bossun GoldDrop'u o an run'da
--     olan herkese yazılır; ölü kalınan sürede yazılmaz, dirilince devam eder.
--   * ResultScreenTime sn sonra herkes tek TeleportAsync ile lobiye (genel sunucu) döner;
--     profil oyuncu ayrılınca kaydedilir. Studio'da teleport yok: sunucu lobiye geri döner.
--   * Ölen oyuncu yeniden doğmaz, run bitene kadar izleyicidir (istemci: RunController).
--     Diriltme şimdilik test düğmesiyle: sadece Studio'da ya da oyunun sahibine açık. Robux ile
--     diriltme taşı mağaza işinde bu isteğe bağlanacak.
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
local TeleportService = game:GetService("TeleportService")

local Config = require(ReplicatedStorage.Shared.Config)
local Chests = require(ReplicatedStorage.Shared.Progression.Chests)
local Difficulty = require(ReplicatedStorage.Shared.Progression.Difficulty)
local Onboarding = require(ReplicatedStorage.Shared.Progression.Onboarding)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local Analytics = require(ServerScriptService.Server.Core.Analytics)
local RewardLedger = require(ServerScriptService.Server.Core.RewardLedger)
local ServerRole = require(ServerScriptService.Server.Core.ServerRole)
local DataService = require(ServerScriptService.Server.Services.DataService)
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
local difficulty: Types.DifficultyMode = Difficulty.Get(Difficulty.DEFAULT) :: Types.DifficultyMode
local recipients: { Player } = {} -- her öldürmede yeniden doldurulur
local chestRandom = Random.new()
local roundsDone = 0 -- bu run'da tamamlanan raund (Config.Chests.RoundLength)
local firstRoundDone: { [Player]: boolean } = {} -- ilk raund chest puanını alan oyuncular
local runId = "" -- analitik funnel oturumu (her run'da yeni)
local runFunnelStep: { [Player]: number } = {} -- oyuncunun bu run'da ulaştığı Run funnel adımı

local WAVES = Config.Waves[Config.Swarm.DefaultWaveSet].Waves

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
	return Analytics.Fields(`Difficulty - {difficulty.Id}`, `Players - {#Players:GetPlayers()}`)
end

local function runStep(player: Player, step: number)
	if (runFunnelStep[player] or 0) >= step then
		return
	end
	runFunnelStep[player] = step
	Analytics.RunStepEvent(player, runId, step, runFields())
end

-- Run'da toplanan altın, zorluk çarpanıyla (run sonunda verilecek miktar). Oyuncunun "RunGold"
-- niteliği; sadece gösterim.
local function publishRunGold(player: Player)
	player:SetAttribute("RunGold", math.floor(ledger:Get(player, "Gold") * difficulty.Gold + 0.5))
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

-- Herkes düşünce ReviveWindow sn beklenir (ReplicatedStorage "DefeatAt" = bitiş anı, sunucu saati);
-- bu sürede biri dirilirse (taşla ya da satın alarak) run sürer, yoksa yenilgi (checkDefeat).
local defeatToken = 0

local function clearDefeatTimer()
	defeatToken += 1
	ReplicatedStorage:SetAttribute("DefeatAt", nil)
end

-- Run arenasındaki doğma noktası (Config/Lobby RunSpawnName). Sadece run başında ve dirilmede aranır.
local function findRunSpawn(): BasePart?
	local spawnPart = workspace:FindFirstChild(SETTINGS.RunSpawnName, true)
	return if spawnPart and spawnPart:IsA("BasePart") then spawnPart else nil
end

-- Oyuncuyu arenaya koyar; oyuncular yan yana dizilir. Harita yoksa eski yer (dünya merkezi).
local function moveToArena(player: Player, index: number)
	local character = player.Character
	if character == nil then
		return
	end
	local spawnPart = findRunSpawn()
	local offset = (index - 1) * 4 - 6
	local target = if spawnPart
		then CFrame.new(spawnPart.Position + Vector3.new(offset, spawnPart.Size.Y / 2 + 3, 0))
		else CFrame.new(offset, 4, 0)
	SecurityService:AllowTeleport(player)
	character:PivotTo(target)
end

local runEndedCallbacks: { (player: Player, result: string, time: number, kills: number) -> () } = {}

-- Run bitince her oyuncu için çağrılır (ödüller profile yazıldıktan sonra; ör. günlük görevler).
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
		print(`[Match] Zorluk: {difficulty.Id}`)
		ended = false
		kills = 0
		ledger:Clear()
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
				moveToArena(player, i)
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
		SwarmService:StartRun()
	end
end

-- Lobiye dönüş: tüm oyuncular tek TeleportAsync ile aynı genel lobi sunucusuna gider.
local function returnToLobby()
	local players = Players:GetPlayers()
	if #players == 0 then
		return
	end
	if RunService:IsStudio() then
		print("[Match] Studio: teleport yok, sunucu lobiye dönüyor")
		Players.CharacterAutoLoads = true
		ServerRole.Set("Lobby")
		for _, player in players do
			task.spawn(function()
				player:LoadCharacter()
			end)
		end
		return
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
		players = Players:GetPlayers()
		if #players == 0 then
			return
		end
	end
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

local function endRun(result: "Victory" | "Defeat" | "Complete")
	if ended or not SwarmService.Running then
		return
	end
	clearDefeatTimer()
	creditRounds() -- run tam raund sınırında bittiyse o raund da sayılır
	ended = true
	local time = SwarmService:GetRunTime()
	local runState = ReplicatedStorage:FindFirstChild("RunState")
	local level = runState and runState:GetAttribute("Level")
	SwarmService:StopRun()
	print(`[Match] Run bitti: {result}, {math.floor(time)} sn, {kills} öldürme`)

	local nextId = if result == "Victory" then Difficulty.NextOf(difficulty.Id) else nil
	for _, player in Players:GetPlayers() do
		local rewards = ledger:Take(player)
		-- VIP Game Pass'i run altınına oran ekler (ShopService "PassGoldBonus" niteliği).
		local passBonus = tonumber(player:GetAttribute("PassGoldBonus")) or 0
		local gold = math.floor((rewards.Gold or 0) * difficulty.Gold * (1 + passBonus) + 0.5)
		local chestCount = Chests.Count(rewards.Chests or 0, difficulty.Chests)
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
		local data = DataService:GetData(player)
		-- Yeni oyuncu rehberinin ilk run'ı: ne olursa olsun en az 1 chest, sonra "chest aç" adımı.
		local firstRun = data ~= nil and data.TutorialStep <= Onboarding.Steps.Run
		if firstRun and chestCount == 0 then
			local id = Config.Onboarding.FirstRunChest
			chests[id] = (chests[id] or 0) + 1
			chestCount += 1
		end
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
				if nextId and table.find(data.ClearedDifficulties, nextId) == nil then
					unlocked = nextId
				end
			end
		else
			warn(`[Match] {player.Name} profili yüklü değil, {gold} altın ve {chestCount} chest yazılamadı`)
		end
		local summary: Types.RunSummary = {
			Result = result,
			Time = time,
			Kills = kills,
			Level = if type(level) == "number" then level else 1,
			Gold = gold,
			ReturnIn = SETTINGS.ResultScreenTime,
			Difficulty = difficulty.Id,
			Unlocked = unlocked,
			Chests = chests,
		}
		Remotes.RunEnded:FireClient(player, summary)
		for _, callback in runEndedCallbacks do
			task.spawn(callback, player, result, time, kills)
		end
	end
	task.delay(SETTINGS.ResultScreenTime, returnToLobby)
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
	local goldDrop = Config.Units[mob.TypeId].GoldDrop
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
	if boss and boss.Kind == "MainBoss" then
		endRun("Victory")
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

local function checkDefeat()
	if ended or not SwarmService.Running then
		return
	end
	if anyoneInRun() then
		if ReplicatedStorage:GetAttribute("DefeatAt") ~= nil then
			clearDefeatTimer()
		end
		return
	end
	-- Studio: tek kişiyle diriltmeyi denemek için yenilgi kapatılabilir.
	if RunService:IsStudio() and workspace:GetAttribute("SwarmNoDefeat") == true then
		return
	end
	if #Players:GetPlayers() == 0 or ReplicatedStorage:GetAttribute("DefeatAt") ~= nil then
		return
	end
	if SETTINGS.ReviveWindow <= 0 then
		endRun("Defeat")
		return
	end
	defeatToken += 1
	local token = defeatToken
	ReplicatedStorage:SetAttribute("DefeatAt", workspace:GetServerTimeNow() + SETTINGS.ReviveWindow)
	task.delay(SETTINGS.ReviveWindow, function()
		if token ~= defeatToken then
			return
		end
		ReplicatedStorage:SetAttribute("DefeatAt", nil)
		if not ended and SwarmService.Running and not anyoneInRun() and #Players:GetPlayers() > 0 then
			endRun("Defeat")
		end
	end)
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

local function activate()
	if active then
		return
	end
	active = true
	onPlayersChanged()
end

-- Studio'daki teleport benzetimi: lobi sunucusu bu oyuncularla run'a dönüşür.
function MatchService.BeginLocalRun(_self: typeof(MatchService), players: { Player }, difficultyId: string?)
	expected = #players
	requestedDifficulty = difficultyId
	ServerRole.Set("Run")
	for i, player in players do
		moveToArena(player, i)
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
local reviving: { [Player]: boolean } = {}

local function revive(player: Player): boolean
	if ended or not SwarmService.Running or reviving[player] or player:GetAttribute("OutOfRun") ~= true then
		return false
	end
	local anchor: CFrame? = nil
	for _, other in Players:GetPlayers() do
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
		SecurityService:AllowTeleport(player)
		character:PivotTo(anchor * CFrame.new(4, 0, 0))
		local shield = Instance.new("ForceField")
		shield.Visible = true
		shield.Parent = character
		task.delay(SETTINGS.ReviveShieldTime, function()
			shield:Destroy()
		end)
	end
	reviving[player] = nil
	print(`[Match] {player.Name} dirildi`)
	checkDefeat() -- bekleyen yenilgi sayacını iptal eder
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
	if ended or not SwarmService.Running or player:GetAttribute("OutOfRun") ~= true then
		return "NotDead"
	end
	if useReviveStone(player, "Stone") then
		return "Revived"
	end
	local data = DataService:GetData(player)
	if data and data.ReviveStones > 0 then
		return "Failed"
	end
	return if ShopService:PromptProduct(player, Config.Shop.ReviveProduct) then "Prompted" else "Unavailable"
end

function MatchService:Start()
	SecurityService:Guard(Remotes.ReviveRequest, "ReviveRequest", function(player)
		MatchService:RequestRevive(player)
	end)
	-- Ölüyken satın alınan taş hemen kullanılır (satın alımdan sonra 2 sn içinde dirilme).
	ShopService:OnGranted(function(player, product)
		if (product.Grant.ReviveStones or 0) > 0 then
			useReviveStone(player, "Purchase")
		end
	end)
	SwarmService:SetStartingWeaponProvider(equippedWeapon)
	SwarmService:OnMobKilled(onMobKilled)
	SwarmService:OnPlayerOut(function(player)
		if not ended then
			local time = SwarmService:GetRunTime()
			Analytics.Custom(
				player,
				"PlayerDied",
				math.floor(time),
				Analytics.Fields(`Difficulty - {difficulty.Id}`, `Wave - {waveAt(time)}`, minuteField(time))
			)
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
	-- Run sürerken (yeniden) katılan oyuncunun karakteri otomatik yüklenmez: elle yükle.
	Players.PlayerAdded:Connect(function(player)
		if active and SwarmService.Running and not Players.CharacterAutoLoads then
			player:LoadCharacter()
			moveToArena(player, #Players:GetPlayers())
		end
	end)
	RunService.Heartbeat:Connect(function()
		if SwarmService.Running and not ended then
			creditRounds()
			if firstRunLimit and SwarmService:GetRunTime() >= firstRunLimit then
				endRun("Complete")
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		ledger:Remove(player)
		firstRoundDone[player] = nil
		reviving[player] = nil
		runFunnelStep[player] = nil
		task.defer(onPlayersChanged)
		task.defer(checkDefeat)
	end)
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
