--!strict
-- Günlük ödül ve görevler (iş planı F3-10).
--   * Gün = sunucunun UTC gün numarası (os.time() // 86400). İstemciden saat ya da gün alınmaz;
--     cihaz saatini değiştirmek hiçbir şey kazandırmaz. Gün 00:00 UTC'de döner.
--   * Giriş serisi: günde bir kez "ClaimLogin". Dün alındıysa seri +1, daha eskiyse 1'e döner.
--     Ödül Config.Daily.LoginRewards[(seri - 1) % #liste + 1].
--   * Görevler: her gün QuestsPerDay tane, oyuncu + gün tohumuyla havuzdan çekilir (aynı gün
--     yeniden girince aynı görevler). İlerleme run sonu, chest açma ve Soul roll'dan gelir.
--     Hedefe ulaşan görevin ödülü "ClaimQuest" ile alınır.
--   * Pasif ağaç: "Günlük Altın" giriş ödülüne altın ekler; "Çevrimdışı Altın" lobiye girişte aradaki
--     süre için saatte OfflineGoldPerHour verir (en fazla Config/PassiveTree OfflineMaxHours, OfflineMinMinutes'tan
--     kısa aralar sayılmaz). Son çevrimiçi zamanı profilde LastOnline, oyundayken dakikada bir yazılır.
-- Profilde Daily (Data/Schema). İstemci sadece istek gönderir: DailyRequest ("ClaimLogin" |
-- "ClaimQuest", görev sırası).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local Tree = require(ReplicatedStorage.Shared.Progression.PassiveTree)
local Analytics = require(ServerScriptService.Server.Core.Analytics)
local ServerRole = require(ServerScriptService.Server.Core.ServerRole)
local DataService = require(ServerScriptService.Server.Services.DataService)
local EquipmentService = require(ServerScriptService.Server.Services.EquipmentService)
local GachaService = require(ServerScriptService.Server.Services.GachaService)
local MatchService = require(ServerScriptService.Server.Services.MatchService)
local SecurityService = require(ServerScriptService.Server.Services.SecurityService)

local SECONDS_PER_DAY = 86400

local DailyService = {
	Name = "DailyService",
}

local questById: { [string]: Types.DailyQuest } = {}
for _, quest in Config.Daily.Quests do
	questById[quest.Id] = quest
end

-- Sadece Studio testleri için: günü kaydırır (SwarmDebug "dayshift"). Gerçek oyunda hep 0.
local dayOffset = 0

local function today(): number
	return os.time() // SECONDS_PER_DAY + dayOffset
end

-- Bugünün görevleri: oyuncu + gün tohumuyla karıştırılmış havuzun ilk QuestsPerDay tanesi.
local function rollQuests(player: Player, day: number): { { Id: string, Progress: number, Claimed: boolean } }
	local pool = table.clone(Config.Daily.Quests)
	local random = Random.new(player.UserId * 100003 + day)
	for i = #pool, 2, -1 do
		local j = random:NextInteger(1, i)
		pool[i], pool[j] = pool[j], pool[i]
	end
	local quests = {}
	for i = 1, Config.Daily.QuestsPerDay do
		table.insert(quests, { Id = pool[i].Id, Progress = 0, Claimed = false })
	end
	return quests
end

-- Gün döndüyse görevleri yeniler. Her işlemden önce çağrılır.
local function refresh(player: Player, data: any)
	local day = today()
	if data.Daily.QuestDay ~= day then
		data.Daily.QuestDay = day
		data.Daily.Quests = rollQuests(player, day)
	end
end

function DailyService.Publish(_self: typeof(DailyService), player: Player)
	local data = DataService:GetData(player)
	if data == nil then
		return
	end
	refresh(player, data)
	local daily = data.Daily
	local day = today()
	local claimed = daily.LastLoginDay == day
	-- Şimdi alınırsa serinin kaçıncı günü olur (alındıysa bugünkü seri).
	local nextStreak = if claimed then daily.Streak elseif daily.LastLoginDay == day - 1 then daily.Streak + 1 else 1
	Remotes.DailyState:FireClient(player, {
		LoginClaimed = claimed,
		Streak = nextStreak,
		Quests = daily.Quests,
		-- Sıfırlanma anı, sunucu saatiyle (istemci workspace:GetServerTimeNow ile geri sayar).
		ResetAt = (day - dayOffset + 1) * SECONDS_PER_DAY,
	})
end

-- Ödülü profile yazar (altın, roll bileti, chest) ve analitiğe gönderir. Başarımlar da kullanır.
function DailyService.Grant(
	_self: typeof(DailyService),
	player: Player,
	data: any,
	reward: Types.DailyReward,
	sku: string
)
	if reward.Gold and reward.Gold > 0 then
		data.Gold += reward.Gold
		Analytics.GoldSource(player, reward.Gold, data.Gold, sku)
	end
	if reward.RollTickets then
		data.RollTickets += reward.RollTickets
		Analytics.Source(player, "RollTickets", reward.RollTickets, data.RollTickets, "Gameplay", sku)
	end
	if reward.Chests then
		for chestId, count in reward.Chests do
			data.Chests[chestId] = (data.Chests[chestId] or 0) + count
		end
		EquipmentService:Publish(player)
	end
	DataService:PublishCurrency(player)
end

-- Bugünün görevlerinde bu türden olanlara ilerleme ekler (hedefte durur).
function DailyService.AddProgress(
	self: typeof(DailyService),
	player: Player,
	kind: Types.DailyQuestKind,
	amount: number
)
	local data = DataService:GetData(player)
	if data == nil or amount <= 0 then
		return
	end
	refresh(player, data)
	local changed = false
	for _, state in data.Daily.Quests do
		local quest = questById[state.Id]
		if quest and quest.Kind == kind and state.Progress < quest.Target then
			state.Progress = math.min(quest.Target, state.Progress + amount)
			changed = true
		end
	end
	if changed then
		self:Publish(player)
	end
end

local function claimLogin(player: Player, data: any)
	local daily = data.Daily
	local day = today()
	if daily.LastLoginDay == day then
		return
	end
	daily.Streak = if daily.LastLoginDay == day - 1 then daily.Streak + 1 else 1
	daily.LastLoginDay = day
	local rewards = Config.Daily.LoginRewards
	DailyService:Grant(player, data, rewards[(daily.Streak - 1) % #rewards + 1], "DailyLogin")
	local treeGold = Tree.Perk(data.TreeNodes, "DailyLoginGold")
	if treeGold > 0 then
		DailyService:Grant(player, data, { Gold = treeGold }, "DailyTreeGold")
	end
	Analytics.Custom(player, "DailyLogin", daily.Streak)
end

local function claimQuest(player: Player, data: any, index: number)
	local state = data.Daily.Quests[index]
	local quest = state and questById[state.Id]
	if quest == nil or state.Claimed or state.Progress < quest.Target then
		return
	end
	state.Claimed = true
	DailyService:Grant(player, data, quest.Reward, "DailyQuest")
	Analytics.Custom(player, "DailyQuest", 1, Analytics.Fields(`Quest - {quest.Id}`))
end

local function onRequest(player: Player, action: unknown, index: unknown)
	local data = DataService:GetData(player)
	if data == nil then
		return
	end
	refresh(player, data)
	if action == "ClaimLogin" then
		claimLogin(player, data)
	elseif action == "ClaimQuest" then
		if type(index) ~= "number" or index % 1 ~= 0 or index < 1 or index > #data.Daily.Quests then
			return
		end
		claimQuest(player, data, index)
	else
		return
	end
	DailyService:Publish(player)
end

-- Studio testi: günü n gün ileri/geri kaydırır ve herkese yeni durumu gönderir.
function DailyService.ShiftDay(self: typeof(DailyService), days: number): number
	if not RunService:IsStudio() then
		return dayOffset
	end
	dayOffset += days
	for _, player in Players:GetPlayers() do
		self:Publish(player)
	end
	return dayOffset
end

-- Çevrimdışı altın: sadece lobide (run'a gidip gelmek çevrimdışı sayılmaz; o sürede LastOnline yazılır).
local function grantOffline(player: Player, data: any)
	local now = os.time()
	local last = tonumber(data.LastOnline) or 0
	data.LastOnline = now
	if last <= 0 or ServerRole.Get() ~= "Lobby" then
		return
	end
	local perHour = Tree.Perk(data.TreeNodes, "OfflineGoldPerHour")
	local seconds = now - last
	if perHour <= 0 or seconds < Config.PassiveTree.OfflineMinMinutes * 60 then
		return
	end
	local hours = math.min(seconds / 3600, Config.PassiveTree.OfflineMaxHours)
	local gold = math.floor(perHour * hours)
	if gold <= 0 then
		return
	end
	data.Gold += gold
	Analytics.GoldSource(player, gold, data.Gold, "OfflineGold")
	DataService:PublishCurrency(player)
	-- İstemcinin bildirim ekranı yüklenene kadar bekle.
	task.delay(5, function()
		if player.Parent then
			Remotes.Notice:FireClient(player, "UI.Notice.OfflineGold", gold)
		end
	end)
end

function DailyService:Init() end

function DailyService:Start()
	SecurityService:Guard(Remotes.DailyRequest, "DailyRequest", onRequest)
	DataService:OnLoaded(function(player)
		local data = DataService:GetData(player)
		if data then
			grantOffline(player, data)
		end
		DailyService:Publish(player)
	end)
	-- Son çevrimiçi zamanı (çevrimdışı altın için): dakikada bir.
	task.spawn(function()
		while true do
			task.wait(60)
			local now = os.time()
			for _, player in Players:GetPlayers() do
				local data = DataService:GetData(player)
				if data then
					data.LastOnline = now
				end
			end
		end
	end)
	MatchService:OnRunEnded(function(player, _result, time, kills)
		DailyService:AddProgress(player, "Runs", 1)
		DailyService:AddProgress(player, "Kills", kills)
		DailyService:AddProgress(player, "RunMinutes", math.floor(time / 60))
	end)
	EquipmentService:OnChestsOpened(function(player, opened)
		DailyService:AddProgress(player, "OpenChests", opened)
	end)
	GachaService:OnRolled(function(player, count)
		DailyService:AddProgress(player, "SoulRolls", count)
	end)
	-- Gün çevrimiçiyken dönerse yeni görevler hemen görünsün.
	local lastDay = today()
	task.spawn(function()
		while true do
			task.wait(30)
			local day = today()
			if day ~= lastDay then
				lastDay = day
				for _, player in Players:GetPlayers() do
					DailyService:Publish(player)
				end
			end
		end
	end)
end

return DailyService
