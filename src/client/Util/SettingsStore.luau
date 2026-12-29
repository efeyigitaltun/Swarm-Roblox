--!strict
-- Oyuncunun ayarları istemcide (Config/Settings). Değişiklik hemen uygulanır, kısa süre sonra sunucuya yazdırılır.
--   SettingsStore.IsOn("DamageNumbers"), SettingsStore.Volume("Music") -> 0..1 ses çarpanı
--   SettingsStore.Observe("Music", callback): hemen bir kez ve her değişiklikte çağrılır
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local PlayerSettings = require(ReplicatedStorage.Shared.Progression.PlayerSettings)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)

local SEND_DELAY = 0.4 -- sn; çubuk sürüklenirken her adım değil, son değer gönderilir

local SettingsStore = {}

local values: { [string]: PlayerSettings.Value } = {}
local observers: { [string]: { () -> () } } = {}
local changedHere: { [string]: boolean } = {} -- bu oturumda oyuncunun değiştirdikleri
local sendTokens: { [string]: number } = {}

for _, item in Config.Settings.Items do
	values[item.Id] = item.Default
	observers[item.Id] = {}
end

local function apply(id: string, value: PlayerSettings.Value)
	if values[id] == value then
		return
	end
	values[id] = value
	for _, callback in observers[id] do
		callback()
	end
end

local function send(id: string)
	local token = (sendTokens[id] or 0) + 1
	sendTokens[id] = token
	task.delay(SEND_DELAY, function()
		if sendTokens[id] == token then
			Remotes.SettingsRequest:FireServer(id, values[id])
		end
	end)
end

function SettingsStore.Get(id: string): PlayerSettings.Value
	return values[id]
end

function SettingsStore.IsOn(id: string): boolean
	return values[id] == true
end

-- Ses çarpanı. Karesi alınır: kulak yüksekliği doğrusal duymaz, çubuğun ortası "yarısı kadar" duyulsun.
function SettingsStore.Volume(id: string): number
	local level = (tonumber(values[id]) or 0) / 100
	return level * level
end

function SettingsStore.Set(id: string, value: PlayerSettings.Value)
	local clean = PlayerSettings.Clean(id, value)
	if clean == nil or clean == values[id] then
		return
	end
	changedHere[id] = true
	apply(id, clean)
	send(id)
end

function SettingsStore.Reset()
	for _, item in Config.Settings.Items do
		SettingsStore.Set(item.Id, item.Default)
	end
end

function SettingsStore.Observe(id: string, callback: () -> ())
	table.insert(observers[id], callback)
	callback()
end

Remotes.SettingsState.OnClientEvent:Connect(function(saved: unknown)
	if type(saved) ~= "table" then
		return
	end
	for id in values do
		if changedHere[id] then
			send(id) -- kayıt yüklenmeden değiştirildiyse sunucu ilk isteği almamış olabilir
		else
			local clean = PlayerSettings.Clean(id, (saved :: { [string]: unknown })[id])
			if clean ~= nil then
				apply(id, clean)
			end
		end
	end
end)

return SettingsStore
