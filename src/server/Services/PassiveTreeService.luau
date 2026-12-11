--!strict
-- Pasif ağaç (iş planı F3-6): düğümler Config/PassiveTree'den, lobide altınla açılır.
--   * Açılmış düğümlerin statları StatService "Tree" kaynağıdır (run sunucusunda da).
--   * Silah ve Soul yuvaları: Progression/PassiveTree.Slots (ProgressionService ve SoulService okur).
-- İstemci sadece düğüm ID'si gönderir; önkoşul ve altın sunucuda kontrol edilir.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Tree = require(ReplicatedStorage.Shared.Progression.PassiveTree)
local Analytics = require(ServerScriptService.Server.Core.Analytics)
local ServerRole = require(ServerScriptService.Server.Core.ServerRole)
local DataService = require(ServerScriptService.Server.Services.DataService)
local SecurityService = require(ServerScriptService.Server.Services.SecurityService)
local SoulService = require(ServerScriptService.Server.Services.SoulService)
local StatService = require(ServerScriptService.Server.Services.StatService)

local PassiveTreeService = {
	Name = "PassiveTreeService",
}

function PassiveTreeService.ApplyStats(_self: typeof(PassiveTreeService), player: Player)
	local data = DataService:GetData(player)
	if data then
		StatService:SetSource(player, "Tree", Tree.Bonuses(data.TreeNodes).Stats)
	end
end

function PassiveTreeService.Publish(_self: typeof(PassiveTreeService), player: Player)
	local data = DataService:GetData(player)
	if data == nil then
		return
	end
	local weapon, soul =
		Tree.Slots(data.UnlockedSlots, data.TreeNodes, tonumber(player:GetAttribute("PassSoulSlots")) or 0)
	Remotes.TreeState:FireClient(player, { Nodes = data.TreeNodes, WeaponSlots = weapon, SoulSlots = soul })
end

-- Hata: (false, "UI.Notice.*", argüman)
function PassiveTreeService.Unlock(
	self: typeof(PassiveTreeService),
	player: Player,
	nodeId: string
): (boolean, string?, number?)
	local data = DataService:GetData(player)
	if data == nil or ServerRole.Get() ~= "Lobby" then
		return false, nil, nil
	end
	local node = Tree.Node(nodeId)
	if node == nil or Tree.CanUnlock(data.TreeNodes, nodeId) ~= nil then
		return false, nil, nil
	end
	if data.Gold < node.Cost then
		return false, "UI.Notice.NotEnoughGold", node.Cost
	end
	data.Gold -= node.Cost
	table.insert(data.TreeNodes, nodeId)
	Analytics.GoldSink(player, node.Cost, data.Gold, "PassiveTree", Analytics.Fields(`Node - {nodeId}`))
	DataService:PublishCurrency(player)
	self:ApplyStats(player)
	self:Publish(player)
	if node.SoulSlots then
		SoulService:Publish(player)
	end
	return true, nil, nil
end

function PassiveTreeService:Init() end

function PassiveTreeService:Start()
	SecurityService:Guard(Remotes.TreeRequest, "TreeRequest", function(player, nodeId)
		if type(nodeId) ~= "string" then
			return
		end
		local _, notice, cost = PassiveTreeService:Unlock(player, nodeId)
		if notice then
			Remotes.Notice:FireClient(player, notice, cost)
		end
	end)
	DataService:OnLoaded(function(player)
		PassiveTreeService:ApplyStats(player)
		PassiveTreeService:Publish(player)
	end)
end

return PassiveTreeService
