--!strict
-- Oyuncunun ayarlarını (Config/Settings) profile yazar ve girişte istemciye yollar. Ayarların etkisi sadece
-- istemcidedir (ses, görüntü); sunucu değeri denetler ve saklar, oyun mantığında kullanmaz.
-- İstemci: SettingsRequest (ayar ID'si, değer). Sunucu: SettingsState ({ ID -> değer }), profil yüklenince bir kez.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local PlayerSettings = require(ReplicatedStorage.Shared.Progression.PlayerSettings)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local DataService = require(ServerScriptService.Server.Services.DataService)
local SecurityService = require(ServerScriptService.Server.Services.SecurityService)

local SettingsService = {
	Name = "SettingsService",
}

local function onRequest(player: Player, id: unknown, value: unknown)
	local clean = PlayerSettings.Clean(id, value)
	local data = DataService:GetData(player)
	if clean == nil or data == nil then
		return
	end
	local key = id :: string
	-- Varsayılan değer yazılmaz: Config'teki varsayılan sonradan değişirse bu oyuncuya da uygulanır.
	if clean == PlayerSettings.Default(key) then
		data.Settings[key] = nil
	else
		data.Settings[key] = clean
	end
end

function SettingsService:Init()
	SecurityService:Guard(Remotes.SettingsRequest, "SettingsRequest", onRequest)
	DataService:OnLoaded(function(player, data)
		Remotes.SettingsState:FireClient(player, data.Settings)
	end)
end

function SettingsService:Start() end

return SettingsService
