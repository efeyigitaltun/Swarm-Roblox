--!strict
-- Lobideki haftalık liderlik tabloları (iş planı F4-2; Config/Leaderboard Boards).
--   * "Survival" (Stat EndlessWave): oyuncunun Endless Night'ı bitince (portal ya da düşme) ulaştığı dalga.
--   * "Kills" (Stat RunKills): run bitince takımın o run'daki öldürmesi (her oyuncuya yazılır).
--   * Run sunucusu skoru tablonun bu haftaki OrderedDataStore kapsamına yazar; sadece eskisinden
--     yüksekse (UpdateAsync, en iyi skor). Anahtar tostring(UserId); değer tamsayı. Değer sunucuda
--     hesaplanır, istemciden gelmez.
--   * Hafta Pazartesi 00:00 UTC'de döner: kapsam "week_<n>", yeni hafta boş başlar (haftalık sıfırlama).
--   * Lobi sunucusu: RefreshInterval sn'de bir her tablonun ilk TopCount sırasını okur, adları çözer ve
--     ReplicatedStorage "Board_<Id>" (JSON) niteliğine yazar; haftanın bitişi "BoardWeekEnd".
--     Oyuncunun bu haftaki en iyisi "BoardBest_<Id>" niteliği (girişte okunur).
--   * Lobideki panolar: Workspace.Lobby.<BoardName> (Kişi 3); yoksa yer tutucu. Çizimi istemci yapar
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

type Board = Types.LeaderboardBoard

local weekShift = 0 -- sadece Studio testleri (SwarmDebug "weekshift"); gerçek oyunda hep 0
local mockData: { [string]: { [string]: number } } = {} -- "<StoreName>/week_<n>" -> anahtar -> skor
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

local function boardById(id: string): Board?
	for _, board in SETTINGS.Boards do
		if board.Id == id then
			return board
		end
	end
	return nil
end

local function store(board: Board, week: number): OrderedDataStore
	return DataStoreService:GetOrderedDataStore(board.StoreName, `week_{week}`)
end

local function mockKey(board: Board, week: number): string
	return `{board.StoreName}/week_{week}`
end

-- Oyuncunun bu haftaki en iyi skoru (yoksa 0). Okunamazsa nil.
local function readBest(board: Board, userId: number, week: number): number?
	local key = tostring(userId)
	if useMock() then
		local data = mockData[mockKey(board, week)]
		return data and data[key] or 0
	end
	local ok, value = retry("GetAsync", function()
		return store(board, week):GetAsync(key)
	end)
	if not ok then
		return nil
	end
	return if type(value) == "number" then value else 0
end

-- En iyi skoru yazar (eskisi büyük ya da eşitse yazmaz). Yazılan (ya da kalan) en iyiyi döner.
local function writeBest(board: Board, userId: number, value: number, week: number): number?
	local key = tostring(userId)
	if useMock() then
		local scope = mockKey(board, week)
		local data = mockData[scope] or {}
		mockData[scope] = data
		data[key] = math.max(data[key] or 0, value)
		return data[key]
	end
	local best = value
	local ok = retry("UpdateAsync", function()
		store(board, week):UpdateAsync(key, function(old: any): any
			if type(old) == "number" and old >= value then
				best = old
				return nil -- yazma
			end
			return value
		end)
		return true
	end)
	return if ok then best else nil
end

-- İlk count sıra: { { UserId, Value } }.
local function readTop(board: Board, week: number, count: number): { { UserId: number, Value: number } }?
	local list = {}
	if useMock() then
		for key, value in mockData[mockKey(board, week)] or {} do
			table.insert(list, { UserId = tonumber(key) or 0, Value = value })
		end
		table.sort(list, function(a, b)
			return if a.Value ~= b.Value then a.Value > b.Value else a.UserId < b.UserId
		end)
		while #list > count do
			table.remove(list)
		end
		return list
	end
	local ok, page = retry("GetSortedAsync", function()
		return store(board, week):GetSortedAsync(false, count):GetCurrentPage()
	end)
	if not ok or page == nil then
		return nil
	end
	for _, entry in page :: { any } do
		local userId = tonumber(entry.key)
		if userId and type(entry.value) == "number" then
			table.insert(list, { UserId = userId, Value = entry.value })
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
	for _, board in SETTINGS.Boards do
		local best = readBest(board, player.UserId, week)
		if best and player.Parent then
			player:SetAttribute(`BoardBest_{board.Id}`, if best > 0 then best else nil)
		end
	end
end

-- Lobi: tabloyu okur ve istemcilere yayınlar.
local function refresh()
	if refreshing then
		return
	end
	refreshing = true
	local week = weekIndex()
	for _, board in SETTINGS.Boards do
		local top = readTop(board, week, SETTINGS.TopCount)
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
					Value = entry.Value,
				})
			end
			ReplicatedStorage:SetAttribute(`Board_{board.Id}`, HttpService:JSONEncode(entries))
		end
	end
	ReplicatedStorage:SetAttribute("BoardWeekEnd", (week - weekShift + 1) * WEEK + MONDAY)
	if ReplicatedStorage:GetAttribute("BoardWeek") ~= week then
		-- Hafta döndü: herkesin en iyisi yeniden okunur (yeni hafta boş).
		ReplicatedStorage:SetAttribute("BoardWeek", week)
		for _, player in Players:GetPlayers() do
			task.spawn(publishBest, player, week)
		end
	end
	refreshing = false
end

local function isLobby(): boolean
	return ServerRole.Get() == "Lobby"
end

-- Yer tutucu panolar: Workspace.Lobby.<BoardName> yoksa (sadece lobide, Init'te).
local function buildBoards()
	local lobby = workspace:FindFirstChild("Lobby")
	if not SETTINGS.ShowBoard then
		for _, board in SETTINGS.Boards do
			local existing = lobby and lobby:FindFirstChild(board.BoardName, true)
			if existing then
				existing.Parent = nil
			end
		end
		return
	end
	if lobby == nil then
		lobby = Instance.new("Folder")
		lobby.Name = "Lobby"
		lobby.Parent = workspace
	end
	for _, board in SETTINGS.Boards do
		if (lobby :: Instance):FindFirstChild(board.BoardName, true) == nil then
			local part = Instance.new("Part")
			part.Name = board.BoardName
			part.Size = SETTINGS.BoardSize
			-- Ön yüz (tablonun çizildiği yüz, -Z) Facing yönüne bakar.
			local facing = Vector3.new(board.Facing.X, 0, board.Facing.Z).Unit
			part.CFrame = CFrame.lookAt(board.Position, board.Position + facing)
			part.Anchored = true
			part.CanQuery = false
			part.Material = Enum.Material.SmoothPlastic
			part.Color = Color3.fromRGB(28, 22, 40)
			part.Parent = lobby
		end
	end
end

-- Skoru tabloya yazar (sadece bu haftaki en iyisinden yüksekse). Test: SwarmDebug "lbsubmit" /
-- "lbkills"; userId ile sahte oyuncu da yazılabilir.
function LeaderboardService.Submit(
	_self: typeof(LeaderboardService),
	boardId: string,
	userId: number,
	value: number
): number?
	local board = boardById(boardId)
	if board == nil or type(value) ~= "number" or value ~= value or value < 1 then
		return nil
	end
	value = math.min(math.floor(value), board.MaxValue)
	local best = writeBest(board, userId, value, weekIndex())
	local player = Players:GetPlayerByUserId(userId)
	if best and player then
		player:SetAttribute(`BoardBest_{board.Id}`, best)
	end
	return best
end

-- Bu istatistiği tutan tablolara yazar.
local function submitStat(player: Player, stat: string, value: number)
	for _, board in SETTINGS.Boards do
		if board.Stat == stat then
			LeaderboardService:Submit(board.Id, player.UserId, value)
		end
	end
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
		buildBoards()
	end
end

function LeaderboardService:Start()
	MatchService:OnEndlessEnded(function(player, wave)
		submitStat(player, "EndlessWave", wave)
	end)
	MatchService:OnRunEnded(function(player, _result, _time, kills)
		submitStat(player, "RunKills", kills)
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
