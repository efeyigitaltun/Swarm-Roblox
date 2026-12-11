--!strict
-- Lobide parti: davet, kabul, ayrılma, atma, lider. Partiler sadece bu lobi sunucusunda yaşar.
--
--   * Parti en fazla Config.Lobby.MaxPlayers kişi. Davet eden lider olmalı; davet InviteTimeout sn geçerli.
--   * Lider ayrılırsa sıradaki üye lider olur; tek kişi kalan parti dağılır (tek oyuncunun partisi yok).
--   * Roblox Party: aynı Roblox partisiyle (Player.PartyId) gelen oyuncular otomatik aynı partiye girer.
--   * Arkadaş daveti istemcide SocialService:PromptGameInvite ile yapılır; davetle gelen arkadaş
--     bu sunucuya düşer, sonra oyun içi davetle partiye alınır.
--   * İstemciden sadece eylem adı ve hedef UserId gelir; tipler, sınırlar ve hız sınırı burada kontrol edilir.
--   * Portal (LobbyService) partiyi birlikte götürür: lider portala girince tüm üyeler sıraya girer.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local ServerRole = require(ServerScriptService.Server.Core.ServerRole)
local SecurityService = require(ServerScriptService.Server.Services.SecurityService)

local SETTINGS = Config.Lobby

export type Party = {
	Leader: Player,
	Members: { Player }, -- lider dahil, katılma sırasına göre
	RobloxPartyId: string?, -- Roblox partisinden kurulduysa
}

local PartyService = {
	Name = "PartyService",
}

local partyOf: { [Player]: Party } = {}
local invites: { [Player]: { [Player]: number } } = {} -- hedef -> davet eden -> son geçerlilik (os.clock)
local requestTimes: { [Player]: { number } } = {}
local changedCallbacks: { () -> () } = {}
local quickJoinHandler: ((player: Player) -> ())? = nil

-- Durum yayını -----------------------------------------------------------------------------
local function sendState(player: Player)
	local party = partyOf[player]
	local members: { number } = {}
	if party then
		for _, member in party.Members do
			table.insert(members, member.UserId)
		end
	end
	local pending: { number } = {}
	local now = os.clock()
	for inviter, expiry in invites[player] or {} do
		if expiry > now and inviter.Parent == Players then
			table.insert(pending, inviter.UserId)
		end
	end
	Remotes.PartyState:FireClient(player, {
		Leader = if party then party.Leader.UserId else nil,
		Members = members,
		Invites = pending,
	})
end

local function changed(players: { Player })
	for _, player in players do
		if player.Parent == Players then
			sendState(player)
		end
	end
	for _, callback in changedCallbacks do
		task.spawn(callback)
	end
end

-- Parti işlemleri -------------------------------------------------------------------------
local function removeFromParty(player: Player)
	local party = partyOf[player]
	if party == nil then
		return
	end
	partyOf[player] = nil
	local index = table.find(party.Members, player)
	if index then
		table.remove(party.Members, index)
	end
	local affected = table.clone(party.Members)
	table.insert(affected, player)
	if #party.Members <= 1 then
		for _, member in party.Members do
			partyOf[member] = nil
		end
		table.clear(party.Members)
	elseif party.Leader == player then
		party.Leader = party.Members[1]
	end
	changed(affected)
end

local function addToParty(party: Party, player: Player): boolean
	if #party.Members >= SETTINGS.MaxPlayers or table.find(party.Members, player) then
		return false
	end
	if partyOf[player] then
		removeFromParty(player)
	end
	table.insert(party.Members, player)
	partyOf[player] = party
	local target = invites[player]
	if target then
		table.clear(target)
	end
	changed(party.Members)
	return true
end

local function newParty(leader: Player): Party
	local party: Party = { Leader = leader, Members = { leader } }
	partyOf[leader] = party
	return party
end

-- İstek doğrulama -------------------------------------------------------------------------
local function allowRequest(player: Player): boolean
	local times = requestTimes[player]
	if times == nil then
		times = {}
		requestTimes[player] = times
	end
	local list = times :: { number }
	local now = os.clock()
	while #list > 0 and now - list[1] > SETTINGS.PartyRequestWindow do
		table.remove(list, 1)
	end
	if #list >= SETTINGS.PartyRequestLimit then
		return false
	end
	table.insert(list, now)
	return true
end

-- Tam sayı ve bu sunucudaki bir oyuncu olmalı. Studio'nun test oyuncularının (Clients and Servers)
-- UserId'si negatiftir (-1, -2 ...), o yüzden sadece 0 reddedilir.
local function playerFromUserId(value: unknown): Player?
	if type(value) ~= "number" or value ~= value or value % 1 ~= 0 or value == 0 or math.abs(value) > 2 ^ 53 then
		return nil
	end
	return Players:GetPlayerByUserId(value)
end

local handlers: { [string]: (player: Player, target: Player?) -> () } = {}

handlers.Invite = function(player, target)
	if target == nil or target == player then
		return
	end
	local party = partyOf[player]
	if party and party.Leader ~= player then
		return -- sadece lider davet eder
	end
	if party and (#party.Members >= SETTINGS.MaxPlayers or table.find(party.Members, target)) then
		return
	end
	local list = invites[target]
	if list == nil then
		list = {}
		invites[target] = list
	end
	(list :: { [Player]: number })[player] = os.clock() + SETTINGS.InviteTimeout
	sendState(target)
end

handlers.Accept = function(player, inviter)
	local list = invites[player]
	if inviter == nil or list == nil then
		return
	end
	local expiry = list[inviter]
	list[inviter] = nil
	if expiry == nil or expiry < os.clock() then
		sendState(player)
		return
	end
	local party = partyOf[inviter]
	if party and party.Leader ~= inviter then
		sendState(player)
		return -- davet eden artık lider değil
	end
	local target = party or newParty(inviter)
	if not addToParty(target, player) and #target.Members <= 1 then
		partyOf[inviter] = nil -- dolu ya da geçersiz: tek kişilik parti bırakma
	end
	sendState(player)
end

handlers.Decline = function(player, inviter)
	local list = invites[player]
	if inviter and list then
		list[inviter] = nil
	end
	sendState(player)
end

handlers.Leave = function(player)
	removeFromParty(player)
end

handlers.Kick = function(player, target)
	local party = partyOf[player]
	if target == nil or target == player or party == nil or party.Leader ~= player then
		return
	end
	if partyOf[target] == party then
		removeFromParty(target)
	end
end

handlers.QuickJoin = function(player)
	if quickJoinHandler then
		quickJoinHandler(player)
	end
end

local function onRequest(player: Player, action: unknown, targetUserId: unknown)
	if ServerRole.Get() ~= "Lobby" or type(action) ~= "string" then
		return
	end
	local handler = handlers[action]
	if handler == nil or not allowRequest(player) then
		return
	end
	handler(player, playerFromUserId(targetUserId))
end

-- Roblox partisi: aynı PartyId ile gelenler aynı oyun içi partiye.
local function joinRobloxParty(player: Player)
	local partyId = player.PartyId
	if partyId == "" then
		return
	end
	for other, party in partyOf do
		if other ~= player and party.RobloxPartyId == partyId and other.PartyId == partyId then
			if addToParty(party, player) then
				return
			end
		end
	end
	for _, other in Players:GetPlayers() do
		if other ~= player and other.PartyId == partyId and partyOf[other] == nil then
			local party = newParty(other)
			party.RobloxPartyId = partyId
			addToParty(party, player)
			return
		end
	end
end

-- Herkese açık API -------------------------------------------------------------------------

-- Oyuncunun partisi; tek başınaysa nil.
function PartyService.GetParty(_self: typeof(PartyService), player: Player): Party?
	return partyOf[player]
end

-- Portalda birlikte gidecek grup: partideyse tüm üyeler (lider önce), değilse sadece kendisi.
function PartyService.GetGroup(_self: typeof(PartyService), player: Player): { Player }
	local party = partyOf[player]
	if party == nil then
		return { player }
	end
	local group = { party.Leader }
	for _, member in party.Members do
		if member ~= party.Leader then
			table.insert(group, member)
		end
	end
	return group
end

function PartyService.IsLeaderOrSolo(_self: typeof(PartyService), player: Player): boolean
	local party = partyOf[player]
	return party == nil or party.Leader == player
end

-- Parti değişince (LobbyService portal sıralarını yeniden kontrol eder).
function PartyService.OnChanged(_self: typeof(PartyService), callback: () -> ())
	table.insert(changedCallbacks, callback)
end

-- Hızlı katılı LobbyService işler (portallar onda).
function PartyService.SetQuickJoinHandler(_self: typeof(PartyService), handler: (player: Player) -> ())
	quickJoinHandler = handler
end

-- Test için: isteği sunucu tarafında, istemciden gelmiş gibi işler (doğrulamadan geçer).
function PartyService.HandleRequest(_self: typeof(PartyService), player: Player, action: unknown, targetUserId: unknown)
	onRequest(player, action, targetUserId)
end

function PartyService:Init() end

function PartyService:Start()
	SecurityService:Guard(Remotes.PartyRequest, "PartyRequest", onRequest)
	local function added(player: Player)
		if ServerRole.Get() ~= "Lobby" then
			return
		end
		joinRobloxParty(player)
		sendState(player)
	end
	Players.PlayerAdded:Connect(added)
	for _, player in Players:GetPlayers() do
		task.spawn(added, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		removeFromParty(player)
		invites[player] = nil
		requestTimes[player] = nil
		for target, list in invites do
			if list[player] then
				list[player] = nil
				sendState(target)
			end
		end
	end)
end

return PartyService
