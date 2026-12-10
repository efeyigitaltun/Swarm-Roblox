--!strict
-- Run sunucusunda run'ın ne zaman başlayacağı.
--
--   * Lobi oyuncuları tek TeleportAsync ile getirir; TeleportData.Expected kaç kişi geleceğini söyler.
--     (Sunucudan gönderilir ama istemci join verisini değiştirebileceği için sadece 1..MaxPlayers
--     aralığında bir bekleme ipucu olarak kullanılır.)
--   * Beklenen herkes gelince ya da ilk oyuncudan RunWaitTime sn sonra run başlar.
--   * Herkes çıkınca run durur (ayrılmış sunucu boşalınca Roblox kapatır).
--   * Studio'da: Workspace "SwarmAutoRun" = false ise run kendiliğinden başlamaz (testler için).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local ServerRole = require(ServerScriptService.Server.Core.ServerRole)
local SwarmService = require(ServerScriptService.Server.Services.SwarmService)

local SETTINGS = Config.Lobby

local MatchService = {
	Name = "MatchService",
}

local active = false
local expected = 1
local waitToken = 0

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

local function publish(waiting: boolean)
	ReplicatedStorage:SetAttribute("RunWaiting", waiting)
	ReplicatedStorage:SetAttribute("RunExpected", expected)
end

local function startRun()
	waitToken += 1
	publish(false)
	if not SwarmService.Running then
		SwarmService:StartRun()
	end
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
function MatchService.BeginLocalRun(_self: typeof(MatchService), players: { Player })
	expected = #players
	ServerRole.Set("Run")
	for i, player in players do
		local character = player.Character
		if character then
			character:PivotTo(CFrame.new((i - 1) * 4 - 6, 4, 0))
		end
	end
	startRun()
end

function MatchService:Init()
	publish(false)
end

function MatchService:Start()
	Players.PlayerAdded:Connect(onPlayersChanged)
	Players.PlayerRemoving:Connect(function()
		task.defer(onPlayersChanged)
	end)
	if ServerRole.Get() == "Run" then
		activate()
	end
	ServerRole.Changed:Connect(function(role)
		if role == "Run" then
			activate()
		end
	end)
end

return MatchService
