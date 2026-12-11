--!strict
-- Hata kaydı (Config/ErrorLog), beta için.
--   * Sunucu: ScriptContext.Error (hata + script) ve LogService.MessageOut (warn, IncludeWarnings).
--   * İstemci: ClientErrors remote'u (istemci kendisi toplar, seyrek ve toplu gönderir).
-- Aynı hata tek satırda sayılır (sayılar "#" yapılır). Her sunucu FlushInterval'de birikenleri
-- MemoryStoreSortedMap'teki ortak özete ekler (anahtar = hata imzası, sıralama = toplam sayı).
-- Test edenler (TestService:IsTester) ErrorLogRequest ile en sık görülenleri alır.
-- Studio'da ortak özet bellek içidir.
local LogService = game:GetService("LogService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ScriptContext = game:GetService("ScriptContext")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local SecurityService = require(ServerScriptService.Server.Services.SecurityService)
local TestService = require(ServerScriptService.Server.Services.TestService)

local SETTINGS = Config.ErrorLog

local ErrorLogService = {
	Name = "ErrorLogService",
}

type Pending = Types.ErrorLogEntry & { Unsent: number }

local entries: { [string]: Pending } = {} -- bu sunucuda görülenler (imza -> kayıt)
local uniqueCount = 0
local overflow = 0 -- MaxUnique dolduktan sonra gelen yeni hatalar
local mockStore: { [string]: { Value: Types.ErrorLogEntry, Sort: number } } = {}
local sortedMap: MemoryStoreSortedMap? = nil
local recording = false -- kendi uyarılarımız döngüye girmesin

local function useMock(): boolean
	return RunService:IsStudio() or sortedMap == nil
end

local function ignored(message: string): boolean
	for _, pattern in SETTINGS.Ignore do
		if string.find(message, pattern, 1, true) then
			return true
		end
	end
	return false
end

-- Sayılar ve uzun boşluklar normalleşir: "Player_123 hit 5" ve "Player_456 hit 7" aynı hata.
local function normalize(message: string): string
	local text = string.gsub(message, "%d+", "#")
	text = string.gsub(text, "%s+", " ")
	return string.sub(text, 1, SETTINGS.MaxMessageLength)
end

-- Kısa, MemoryStore anahtarına uygun imza (djb2).
local function hash(text: string): string
	local h = 5381
	for i = 1, #text do
		h = (h * 33 + string.byte(text, i)) % 4294967296
	end
	return string.format("%08x", h)
end

-- Hata ekler (Kind: "Server" | "Warning" | "Client").
function ErrorLogService.Record(_self: typeof(ErrorLogService), kind: string, message: string, source: string?)
	if not SETTINGS.Enabled or recording or message == "" or ignored(message) then
		return
	end
	recording = true
	local text = normalize(message)
	local key = `{kind}_{hash(text)}`
	local entry = entries[key]
	if entry == nil then
		if uniqueCount >= SETTINGS.MaxUnique then
			overflow += 1
			recording = false
			return
		end
		uniqueCount += 1
		entry = {
			Kind = kind,
			Message = text,
			Source = string.sub(source or "", 1, 120),
			Count = 0,
			Last = 0,
			Unsent = 0,
		}
		entries[key] = entry
	end
	local current = entry :: Pending
	current.Count += 1
	current.Unsent += 1
	current.Last = os.time()
	recording = false
end

-- Birikenleri ortak özete ekler.
local function flush()
	for key, entry in entries do
		local unsent = entry.Unsent
		if unsent > 0 then
			entry.Unsent = 0
			local value: Types.ErrorLogEntry = {
				Kind = entry.Kind,
				Message = entry.Message,
				Source = entry.Source,
				Count = unsent,
				Last = entry.Last,
			}
			if useMock() then
				local old = mockStore[key]
				value.Count += if old then old.Value.Count else 0
				mockStore[key] = { Value = value, Sort = value.Count }
			else
				local map = sortedMap :: MemoryStoreSortedMap
				local ok, err = pcall(function()
					map:UpdateAsync(key, function(old: any, _sort: any)
						if type(old) == "table" and type(old.Count) == "number" then
							value.Count += old.Count
						end
						return value, value.Count
					end, SETTINGS.Expiration)
				end)
				if not ok then
					entry.Unsent += unsent -- sonra yeniden dene
					recording = true
					warn(`[ErrorLog] özet yazılamadı: {err}`)
					recording = false
					return
				end
			end
		end
	end
end

-- Ortak özet: en sık görülenler (çoktan aza).
function ErrorLogService.GetGlobal(_self: typeof(ErrorLogService)): { Types.ErrorLogEntry }
	local list: { Types.ErrorLogEntry } = {}
	if useMock() then
		for _, item in mockStore do
			table.insert(list, item.Value)
		end
		table.sort(list, function(a, b)
			return a.Count > b.Count
		end)
		while #list > SETTINGS.MaxShown do
			table.remove(list)
		end
		return list
	end
	local map = sortedMap :: MemoryStoreSortedMap
	local ok, items = pcall(function()
		return map:GetRangeAsync(Enum.SortDirection.Descending, SETTINGS.MaxShown)
	end)
	if ok and type(items) == "table" then
		for _, item in items :: { any } do
			if type(item.value) == "table" then
				table.insert(list, item.value)
			end
		end
	end
	return list
end

-- Bu sunucuda görülenler (çoktan aza).
function ErrorLogService.GetLocal(_self: typeof(ErrorLogService)): { Types.ErrorLogEntry }
	local list: { Types.ErrorLogEntry } = {}
	for _, entry in entries do
		table.insert(list, {
			Kind = entry.Kind,
			Message = entry.Message,
			Source = entry.Source,
			Count = entry.Count,
			Last = entry.Last,
		})
	end
	table.sort(list, function(a, b)
		return a.Count > b.Count
	end)
	while #list > SETTINGS.MaxShown do
		table.remove(list)
	end
	return list
end

function ErrorLogService.GetStats(_self: typeof(ErrorLogService)): { [string]: any }
	return { Unique = uniqueCount, Overflow = overflow, Mock = useMock() }
end

-- Test için: birikenleri hemen yazar.
function ErrorLogService.Flush(_self: typeof(ErrorLogService))
	flush()
end

local function onClientErrors(_player: Player, batch: unknown)
	if type(batch) ~= "table" then
		return
	end
	local count = 0
	for _, item in batch :: { any } do
		count += 1
		if count > SETTINGS.ClientBatch then
			break
		end
		if type(item) == "table" and type(item.Message) == "string" then
			local source = if type(item.Source) == "string" then item.Source else ""
			-- Mesaj istemciden gelir: sadece metin olarak saklanır, kesilir, hiçbir şeyi tetiklemez.
			ErrorLogService:Record(
				"Client",
				string.sub(item.Message, 1, SETTINGS.MaxMessageLength),
				string.sub(source, 1, 120)
			)
		end
	end
end

local function onRequest(player: Player)
	if not TestService:IsTester(player) then
		return
	end
	flush()
	Remotes.ErrorLogState:FireClient(player, {
		Global = ErrorLogService:GetGlobal(),
		Local = ErrorLogService:GetLocal(),
		Stats = ErrorLogService:GetStats(),
	})
end

function ErrorLogService:Init()
	if not SETTINGS.Enabled then
		return
	end
	if not RunService:IsStudio() then
		local ok, map = pcall(function()
			return MemoryStoreService:GetSortedMap(SETTINGS.StoreName)
		end)
		sortedMap = if ok then map else nil
	end
	ScriptContext.Error:Connect(function(message: string, trace: string, script: Instance?)
		local source = if script then script:GetFullName() else string.match(trace, "^[^\n]*") or ""
		ErrorLogService:Record("Server", message, source)
	end)
	if SETTINGS.IncludeWarnings then
		LogService.MessageOut:Connect(function(message: string, messageType: Enum.MessageType)
			if messageType == Enum.MessageType.MessageWarning then
				ErrorLogService:Record("Warning", message, "")
			end
		end)
	end
end

function ErrorLogService:Start()
	SecurityService:Guard(Remotes.ClientErrors, "ClientErrors", onClientErrors)
	SecurityService:Guard(Remotes.ErrorLogRequest, "ErrorLogRequest", onRequest)
	if not SETTINGS.Enabled then
		return
	end
	task.spawn(function()
		while true do
			task.wait(SETTINGS.FlushInterval)
			flush()
		end
	end)
	-- Sunucu kapanırken son birikenler de yazılsın.
	game:BindToClose(function()
		flush()
	end)
end

return ErrorLogService
