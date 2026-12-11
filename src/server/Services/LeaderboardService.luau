--!strict
-- Haftalık Endless Night liderlik tablosu (iş planı F4-2).
--   * Run sunucusu: oyuncunun Endless Night'ı bitince (portal ya da düşme) ulaştığı dalga bu haftanın
--     OrderedDataStore kapsamına yazılır; sadece eskisinden yüksekse (UpdateAsync, en iyi skor).
--     Anahtar tostring(UserId); değer dalga (tamsayı). Değer sunucuda hesaplanır, istemciden gelmez.
--   * Hafta Pazartesi 00:00 UTC'de döner: kapsam "week_<n>", yeni hafta boş başlar (haftalık sıfırlama).
--   * Lobi sunucusu: RefreshInterval sn'de bir ilk TopCount sırayı okur, adları çözer ve
--     ReplicatedStorage "EndlessBoard" (JSON) niteliğine yazar; haftanın bitişi "EndlessWeekEnd".
--     Oyuncunun bu haftaki en iyisi "EndlessBest" niteliği (girişte okunur).
--   * Lobideki pano: Workspace.Lobby.<BoardName> (Kişi 3); yoksa yer tutucu. Çizimi istemci yapar
--     (LeaderboardController).
--   * Studio'da DataService gibi sahte (bellekte) tablo kullanılır; gerçek için Workspace
--     "SwarmUseRealData" = true.
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local UserService = game:GetService("UserService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local ServerRole = require(ServerScriptService.Server.Core.ServerRole)
local MatchService = require(ServerScriptService.Server.Services.MatchService)

local SETTINGS = Config.Leaderboard
local WEEK = 7 * 86400
local MONDAY = 4 * 86400 -- 1 Ocak 1970 Perşembe: ilk Pazartesi 5 Ocak
local RETRIES = 3

local LeaderboardService = {
	Name = "LeaderboardService",
}

local weekShift = 0 -- sadece Studio testleri (SwarmDebug "weekshift"); gerçek oyunda hep 0
local mockData: { [string]: { [string]: number } } = {}
local names: { [number]: string } = {} -- UserId -> görünen ad önbelleği
local refreshing = false

local function weekIndex(): number
	return (os.time() - MONDAY) // WEEK + weekShift
end

local function useMock(): boolean
	return RunService:IsStudio() and workspace:GetAttribute("SwarmUseRealData") ~= true
end

local function retry<T>(label: string, fn: () -> T): (boolean, T?)
	for attempt = 1, RETRIES do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		warn(`[Leaderboard] {label} başarısız ({attempt}. deneme): {result}`)
		if attempt < RETRIES then
			task.wait(2 ^ attempt)
		end
	end
	return false, nil
end

local function store(week: number): OrderedDataStore
	return DataStoreService:GetOrderedDataStore(SETTINGS.StoreName, `week_{week}`)
end

-- Oyuncunun bu haftaki en iyi dalgası (yoksa 0). Okunamazsa nil.
local function readBest(userId: number, week: number): number?
	local key = tostring(userId)
	if useMock() then
		local data = mockData[`week_{week}`]
		return data and data[key] or 0
	end
	local ok, value = retry("GetAsync", function()
		return store(week):GetAsync(key)
	end)
	if not ok then
		return nil
	end
	return if type(value) == "number" then value else 0
end

-- En iyi skoru yazar (eskisi büyük ya da eşitse yazmaz). Yazılan (ya da kalan) en iyiyi döner.
local function writeBest(userId: number, wave: number, week: number): number?
	local key = tostring(userId)
	if useMock() then
		local scope = `week_{week}`
		local data = mockData[scope] or {}
		mockData[scope] = data
		data[key] = math.max(data[key] or 0, wave)
		return data[key]
	end
	local best = wave
	local ok = retry("UpdateAsync", function()
		store(week):UpdateAsync(key, function(old: any): any
			if type(old) == "number" and old >= wave then
				best = old
				return nil -- yazma
			end
			return wave
		end)
		return true
	end)
	return if ok then best else nil
end

-- İlk count sıra: { { UserId, Wave } }.
local function readTop(week: number, count: number): { { UserId: number, Wave: number } }?
	local list = {}
	if useMock() then
		for key, value in mockData[`week_{week}`] or {} do
			table.insert(list, { UserId = tonumber(key) or 0, Wave = value })
		end
		table.sort(list, function(a, b)
			return if a.Wave ~= b.Wave then a.Wave > b.Wave else a.UserId < b.UserId
		end)
		while #list > count do
			table.remove(list)
		end
		return list
	end
	local ok, page = retry("GetSortedAsync", function()
		return store(week):GetSortedAsync(false, count):GetCurrentPage()
	end)
	if not ok or page == nil then
		return nil
	end
	for _, entry in page :: { any } do
		local userId = tonumber(entry.key)
		if userId and type(entry.value) == "number" then
			table.insert(list, { UserId = userId, Wave = entry.value })
		end
	end
	return list
end

-- Görünen adları toplu çözer (önbellekli). Oyundakiler doğrudan, diğerleri UserService ile.
local function resolveNames(userIds: { number })
	local missing = {}
	for _, userId in userIds do
		if names[userId] == nil then
			local player = Players:GetPlayerByUserId(userId)
			if player then
				names[userId] = player.DisplayName
			elseif userId > 0 then
				table.insert(missing, userId)
			else
				names[userId] = `Player{-userId}` -- Studio test oyuncuları
			end
		end
	end
	if #missing > 0 then
		local ok, infos = pcall(function()
			return UserService:GetUserInfosByUserIdsAsync(missing)
		end)
		if ok and type(infos) == "table" then
			for _, info in infos :: { any } do
				names[info.Id] = info.DisplayName
			end
		end
	end
end

local function publishBest(player: Player, week: number)
	local best = readBest(player.UserId, week)
	if best and player.Parent then
		player:SetAttribute("EndlessBest", if best > 0 then best else nil)
	end
end

-- Lobi: tabloyu okur ve istemcilere yayınlar.
local function refresh()
	if refreshing then
		return
	end
	refreshing = true
	local week = weekIndex()
	local top = readTop(week, SETTINGS.TopCount)
	if top then
		local ids = {}
		for _, entry in top do
			table.insert(ids, entry.UserId)
		end
		resolveNames(ids)
		local entries: { Types.LeaderboardEntry } = {}
		for i, entry in top do
			table.insert(entries, {
				Rank = i,
				UserId = entry.UserId,
				Name = names[entry.UserId] or "?",
				Wave = entry.Wave,
			})
		end
		ReplicatedStorage:SetAttribute("EndlessBoard", HttpService:JSONEncode(entries))
	end
	ReplicatedStorage:SetAttribute("EndlessWeekEnd", (week - weekShift + 1) * WEEK + MONDAY)
	if ReplicatedStorage:GetAttribute("EndlessWeek") ~= week then
		-- Hafta döndü: herkesin en iyisi yeniden okunur (yeni hafta boş).
		ReplicatedStorage:SetAttribute("EndlessWeek", week)
		for _, player in Players:GetPlayers() do
			task.spawn(publishBest, player, week)
		end
	end
	refreshing = false
end

local function isLobby(): boolean
	return ServerRole.Get() == "Lobby"
end

-- Yer tutucu pano: Workspace.Lobby.<BoardName> yoksa (sadece lobide, Init'te).
local function buildBoard()
	if not SETTINGS.ShowBoard then
		local existing = workspace:FindFirstChild("Lobby")
		local board = existing and existing:FindFirstChild(SETTINGS.BoardName, true)
		if board then
			board.Parent = nil
		end
		return
	end
	local lobby = workspace:FindFirstChild("Lobby")
	if lobby == nil then
		lobby = Instance.new("Folder")
		lobby.Name = "Lobby"
		lobby.Parent = workspace
	end
	if (lobby :: Instance):FindFirstChild(SETTINGS.BoardName, true) then
		return
	end
	local board = Instance.new("Part")
	board.Name = SETTINGS.BoardName
	board.Size = SETTINGS.BoardSize
	-- Ön yüz (tablonun çizildiği yüz) +Z'ye, portallara ve doğma noktasına bakar.
	board.CFrame = CFrame.new(SETTINGS.BoardPosition) * CFrame.Angles(0, math.pi, 0)
	board.Anchored = true
	board.CanQuery = false
	board.Material = Enum.Material.SmoothPlastic
	board.Color = Color3.fromRGB(28, 22, 40)
	board.Parent = lobby
end

-- Test: oyuncunun dalgasını gönderir (SwarmDebug "lbsubmit"); userId ile sahte oyuncu da yazılabilir.
function LeaderboardService.Submit(_self: typeof(LeaderboardService), userId: number, wave: number): number?
	if type(wave) ~= "number" or wave ~= wave or wave < 1 then
		return nil
	end
	wave = math.min(math.floor(wave), SETTINGS.MaxWave)
	local best = writeBest(userId, wave, weekIndex())
	local player = Players:GetPlayerByUserId(userId)
	if best and player then
		player:SetAttribute("EndlessBest", best)
	end
	return best
end

function LeaderboardService.Refresh(_self: typeof(LeaderboardService))
	refresh()
end

-- Studio testi: haftayı kaydırır (haftalık sıfırlamayı denemek için).
function LeaderboardService.ShiftWeek(_self: typeof(LeaderboardService), weeks: number): number
	if not RunService:IsStudio() then
		return weekShift
	end
	weekShift += weeks
	refresh()
	return weekShift
end

function LeaderboardService:Init()
	if isLobby() then
		buildBoard()
	end
end

function LeaderboardService:Start()
	MatchService:OnEndlessEnded(function(player, wave)
		LeaderboardService:Submit(player.UserId, wave)
	end)
	Players.PlayerAdded:Connect(function(player)
		if isLobby() then
			publishBest(player, weekIndex())
		end
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(publishBest, player, weekIndex())
	end
	-- Studio: run bitip sunucu lobiye dönünce tablo hemen yenilenir.
	ServerRole.Changed:Connect(function(role)
		if role == "Lobby" then
			task.spawn(refresh)
		end
	end)
	task.spawn(function()
		while true do
			if isLobby() then
				refresh()
			end
			task.wait(SETTINGS.RefreshInterval)
		end
	end)
end

return LeaderboardService
