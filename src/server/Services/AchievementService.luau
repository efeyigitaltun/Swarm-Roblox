--!strict
-- Başarımlar ve Soul dex (iş planı F4-3).
--   * Tanımlar Config/Achievements'tan gelir; Kişi 2 satır ekleyince çalışır.
--   * İlerleme profilde: Stats (tür -> sayaç). Run sonu (öldürme, run, süre, zafer), Endless Night
--     dalgası (en yüksek), chest açma ve Soul roll'dan gelir. SoulsOwned ve DifficultiesCleared
--     kayıttan sayılır. Hedefe ulaşan başarımın ödülü "Claim" ile alınır (bir kez; Achievements listesi).
--   * Soul dex: sahip olunan Soul'lar (Souls) + run'da takım arkadaşında görülenler (SeenSouls).
-- İstemci sadece istek gönderir: AchievementRequest ("Claim", başarım ID'si).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local Analytics = require(ServerScriptService.Server.Core.Analytics)
local DailyService = require(ServerScriptService.Server.Services.DailyService)
local DataService = require(ServerScriptService.Server.Services.DataService)
local EquipmentService = require(ServerScriptService.Server.Services.EquipmentService)
local GachaService = require(ServerScriptService.Server.Services.GachaService)
local MatchService = require(ServerScriptService.Server.Services.MatchService)
local SecurityService = require(ServerScriptService.Server.Services.SecurityService)
local SwarmService = require(ServerScriptService.Server.Services.SwarmService)

local AchievementService = {
	Name = "AchievementService",
}

local byId: { [string]: Types.AchievementConfig } = {}
for _, achievement in Config.Achievements.Achievements do
	byId[achievement.Id] = achievement
end

-- Zafer sayılan run sonuçları (ana boss yenildi; Endless Night açıkken Escaped / Fallen).
local VICTORY_RESULTS = { Victory = true, Escaped = true, Fallen = true }

-- Türün şu anki değeri (türetilenler kayıttan sayılır).
local function value(data: any, kind: Types.AchievementKind): number
	if kind == "SoulsOwned" then
		local count = 0
		for soulId in data.Souls do
			if Config.Souls[soulId] then
				count += 1
			end
		end
		return count
	elseif kind == "DifficultiesCleared" then
		return #data.ClearedDifficulties
	end
	return data.Stats[kind] or 0
end

local function isDone(data: any, achievement: Types.AchievementConfig): boolean
	return value(data, achievement.Kind) >= achievement.Target
end

function AchievementService.Publish(_self: typeof(AchievementService), player: Player)
	local data = DataService:GetData(player)
	if data == nil then
		return
	end
	local values = {}
	for _, achievement in Config.Achievements.Achievements do
		values[achievement.Kind] = value(data, achievement.Kind)
	end
	local owned = {}
	for soulId, soul in data.Souls do
		owned[soulId] = soul.Tier
	end
	Remotes.AchievementState:FireClient(player, {
		Values = values,
		Claimed = data.Achievements,
		Owned = owned,
		Seen = data.SeenSouls,
	})
end

-- Sayaç değişiminden sonra: yeni tamamlanan başarımlar için duyuru, sonra yayın.
local function changed(player: Player, data: any, before: { [string]: boolean })
	for _, achievement in Config.Achievements.Achievements do
		if not before[achievement.Id] and isDone(data, achievement) then
			Remotes.Notice:FireClient(player, "UI.Notice.AchievementDone", achievement.NameKey)
		end
	end
	AchievementService:Publish(player)
end

local function doneSet(data: any): { [string]: boolean }
	local set = {}
	for _, achievement in Config.Achievements.Achievements do
		set[achievement.Id] = isDone(data, achievement) or table.find(data.Achievements, achievement.Id) ~= nil
	end
	return set
end

-- Sayaca ekler (EndlessWave: en yüksek değer tutulur).
function AchievementService.AddStat(
	_self: typeof(AchievementService),
	player: Player,
	kind: Types.AchievementKind,
	amount: number
)
	local data = DataService:GetData(player)
	if data == nil or amount <= 0 or amount ~= amount then
		return
	end
	local before = doneSet(data)
	if kind == "EndlessWave" then
		data.Stats[kind] = math.max(data.Stats[kind] or 0, math.floor(amount))
	else
		data.Stats[kind] = (data.Stats[kind] or 0) + math.floor(amount)
	end
	changed(player, data, before)
end

local function claim(player: Player, data: any, id: string)
	local achievement = byId[id]
	if achievement == nil or table.find(data.Achievements, id) or not isDone(data, achievement) then
		return
	end
	table.insert(data.Achievements, id)
	DailyService:Grant(player, data, achievement.Reward, "Achievement")
	Analytics.Custom(player, "AchievementClaimed", #data.Achievements, Analytics.Fields(`Achievement - {id}`))
end

local function onRequest(player: Player, action: unknown, id: unknown)
	if action ~= "Claim" or type(id) ~= "string" or #id > 64 then
		return
	end
	local data = DataService:GetData(player)
	if data == nil then
		return
	end
	claim(player, data, id)
	AchievementService:Publish(player)
end

-- Run başında: herkes takım arkadaşlarının kuşandığı Soul'u "görmüş" olur (Soul dex).
local function markSeen()
	local equipped = {}
	for _, player in Players:GetPlayers() do
		local data = DataService:GetData(player)
		if data and data.EquippedSoul and Config.Souls[data.EquippedSoul] then
			equipped[player] = data.EquippedSoul
		end
	end
	for _, player in Players:GetPlayers() do
		local data = DataService:GetData(player)
		if data then
			local added = false
			for other, soulId in equipped do
				if other ~= player and data.Souls[soulId] == nil and table.find(data.SeenSouls, soulId) == nil then
					table.insert(data.SeenSouls, soulId)
					added = true
				end
			end
			if added then
				AchievementService:Publish(player)
			end
		end
	end
end

function AchievementService:Init() end

function AchievementService:Start()
	SecurityService:Guard(Remotes.AchievementRequest, "AchievementRequest", onRequest)
	DataService:OnLoaded(function(player)
		AchievementService:Publish(player)
	end)
	MatchService:OnRunEnded(function(player, result, time, kills)
		local data = DataService:GetData(player)
		if data == nil then
			return
		end
		local before = doneSet(data)
		local stats = data.Stats
		stats.Runs = (stats.Runs or 0) + 1
		stats.Kills = (stats.Kills or 0) + math.max(math.floor(kills), 0)
		stats.RunMinutes = (stats.RunMinutes or 0) + math.max(math.floor(time / 60), 0)
		if VICTORY_RESULTS[result] then
			stats.Victories = (stats.Victories or 0) + 1
		end
		changed(player, data, before)
	end)
	MatchService:OnEndlessEnded(function(player, wave)
		AchievementService:AddStat(player, "EndlessWave", wave)
	end)
	EquipmentService:OnChestsOpened(function(player, opened)
		AchievementService:AddStat(player, "OpenChests", opened)
	end)
	GachaService:OnRolled(function(player, count)
		AchievementService:AddStat(player, "SoulRolls", count) -- yeni Soul'lar da (SoulsOwned) burada görünür
	end)
	SwarmService:OnRunChanged(function(running)
		if running then
			task.defer(markSeen)
		end
	end)
end

return AchievementService
