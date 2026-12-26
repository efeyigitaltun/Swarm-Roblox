--!strict
-- Test paneli: sandık, roll bileti, altın ve Soul parçası verir, bütün zorluk modlarını açar; ekip gacha,
-- Soul, ekipman ve zor modları yayınlanmış oyunda da deneyebilsin. Sadece Studio'da, oyunun sahibine ve
-- Config/Security TesterUserIds'teki oyunculara açık; başkasından gelen istek yok sayılır.
-- Test edebilen oyuncuya "Tester" niteliği verilir (istemci paneli buna göre gösterir).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local WeaponLevel = require(ReplicatedStorage.Shared.Progression.WeaponLevel)
local DataService = require(ServerScriptService.Server.Services.DataService)
local EquipmentService = require(ServerScriptService.Server.Services.EquipmentService)
local SecurityService = require(ServerScriptService.Server.Services.SecurityService)
local SoulService = require(ServerScriptService.Server.Services.SoulService)

local TestService = {
	Name = "TestService",
}

local RARITIES = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" }

function TestService.IsTester(_self: typeof(TestService), player: Player): boolean
	if RunService:IsStudio() or Config.Security.TestPanelForEveryone then
		return true
	end
	if game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId then
		return true
	end
	return table.find(Config.Security.TesterUserIds, player.UserId) ~= nil
end

function TestService.Grant(self: typeof(TestService), player: Player, kind: string): boolean
	local data = DataService:GetData(player)
	if data == nil or not self:IsTester(player) then
		return false
	end
	local grants = Config.Security.TestGrants
	if kind == "Chests" then
		for id in Config.Chests.Types do
			data.Chests[id] = (data.Chests[id] or 0) + grants.Chests
		end
		EquipmentService:Publish(player)
	elseif kind == "Tickets" then
		data.RollTickets += grants.Tickets
	elseif kind == "Gold" then
		data.Gold += grants.Gold
	elseif kind == "ReviveStones" then
		data.ReviveStones += grants.ReviveStones
	elseif kind == "Difficulties" then
		-- Son mod hariç hepsini bitirilmiş sayar: böylece bütün modlar açılır (Progression/Difficulty).
		-- Oda penceresi, oyuncu odaya yeniden girince yeni listeyi alır.
		local modes = Config.Difficulty.Modes
		for i = 1, #modes - 1 do
			if table.find(data.ClearedDifficulties, modes[i].Id) == nil then
				table.insert(data.ClearedDifficulties, modes[i].Id)
			end
		end
	elseif kind == "Weapons" then
		-- Bütün silahlar ve her birinden kopya (kalıcı seviye denemesi için).
		for id, weapon in Config.Weapons do
			if weapon.IsEvolution then
				continue
			end
			if table.find(data.OwnedWeapons, id) == nil then
				table.insert(data.OwnedWeapons, id)
			end
			local progress = WeaponLevel.Get(data.Weapons, id)
			data.Weapons[id] = { Level = progress.Level, Copies = progress.Copies + grants.Weapons }
		end
		EquipmentService:Publish(player)
	elseif kind == "Shards" then
		for _, rarity in RARITIES do
			data.Shards[rarity] = (data.Shards[rarity] or 0) + grants.Shards
		end
		SoulService:Publish(player)
	else
		return false
	end
	DataService:PublishCurrency(player)
	print(`[Test] {player.Name}: {kind}`)
	return true
end

function TestService:Init() end

function TestService:Start()
	SecurityService:Guard(Remotes.TestGrant, "TestGrant", function(player, kind)
		if type(kind) == "string" then
			TestService:Grant(player, kind)
		end
	end)
	local function mark(player: Player)
		player:SetAttribute("Tester", TestService:IsTester(player))
	end
	Players.PlayerAdded:Connect(mark)
	for _, player in Players:GetPlayers() do
		mark(player)
	end
end

return TestService
