--!strict
-- Lobide parti: sol üstteki düğme, parti ekranı (Util/PartyView) ve gelen davet kartı.
-- İstemci sadece istek gönderir: PartyRequest:FireServer(eylem, hedefUserId). Durum sunucudan gelir.
-- Sadece lobi sunucusunda görünür.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local DesignKit = require(script.Parent.Parent.Util.DesignKit)
local FullScreen = require(script.Parent.Parent.Util.FullScreen)
local PartyView = require(script.Parent.Parent.Util.PartyView)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)

local MAX = Config.Lobby.MaxPlayers
local TIMEOUT = Config.Lobby.InviteTimeout
local POPUP_ORDER = 9 -- pencerelerin üstünde, bildirimin (10) altında
local SLIDE = TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

type State = { Leader: number?, Members: { number }, Invites: { number } }

local PartyController = {}

local localPlayer = Players.LocalPlayer :: Player
local gui: ScreenGui
local popupGui: ScreenGui
local view: PartyView.View
local popup: PartyView.Popup
local state: State = { Leader = nil, Members = {}, Invites = {} }
local receivedAt: { [number]: number } = {} -- davet eden -> davetin geldiği an
local sentAt: { [number]: number } = {} -- davet edilen -> davetin gönderildiği an
local shownInvite: number? = nil -- kartta görünen davetin sahibi
local shownSince = 0

local function request(action: string, userId: number?)
	Remotes.PartyRequest:FireServer(action, userId)
end

local function nameOf(userId: number): string
	local player = Players:GetPlayerByUserId(userId)
	return if player then player.DisplayName else tostring(userId)
end

local function isLeaderOrSolo(): boolean
	return state.Leader == nil or state.Leader == localPlayer.UserId
end

local function isWaiting(times: { [number]: number }, userId: number): boolean
	local since = times[userId]
	return since ~= nil and os.clock() - since < TIMEOUT
end

-- Karttaki sıra: lider önce. Partisizken sadece kendisi.
local function seatOrder(): { number }
	if #state.Members == 0 then
		return { localPlayer.UserId }
	end
	local order: { number } = {}
	for _, userId in state.Members do
		if userId == state.Leader then
			table.insert(order, 1, userId)
		else
			table.insert(order, userId)
		end
	end
	return order
end

local function renderCards(order: { number })
	local open = view.Screen.Root.Visible
	for index, card in view.Cards do
		local userId = order[index]
		card.Tile.Frame.Visible = userId ~= nil
		card.Empty.Visible = userId == nil
		PartyView.setCharacter(card, if open then userId else nil)
		if userId then
			local leads = userId == state.Leader
			card.Name.Text = nameOf(userId)
			card.Leader.Visible = leads
			card.Crown.Visible = leads
			card.Kick.Visible = state.Leader == localPlayer.UserId and userId ~= localPlayer.UserId
		end
	end
end

local function renderList()
	if not view.Screen.Root.Visible then
		return
	end
	local canInvite = isLeaderOrSolo() and #state.Members < MAX
	local count = 0
	for _, player in Players:GetPlayers() do
		if player == localPlayer or table.find(state.Members, player.UserId) then
			continue
		end
		count += 1
		local isNew = view.Rows[count] == nil
		local row = view.Row(count)
		if isNew then
			row.Invite.Activated:Connect(function()
				local userId = row.UserId
				if userId and not isWaiting(sentAt, userId) then
					sentAt[userId] = os.clock()
					request("Invite", userId)
					renderList()
					task.delay(TIMEOUT + 0.1, renderList)
				end
			end)
		end
		local waiting = isWaiting(sentAt, player.UserId)
		row.UserId = player.UserId
		row.Name.Text = player.DisplayName
		PartyView.setPicture(row.Picture, player.UserId)
		row.Invite.Visible = canInvite
		row.Invite.Text = Text.Get(if waiting then "UI.Party.InviteSent" else "UI.Party.Invite")
		DesignKit.setSoft(row.Invite, if waiting then "Grey" else "Green")
		row.Invite:SetAttribute("Blocked", waiting)
		row.Frame.Visible = true
	end
	for index = count + 1, #view.Rows do
		view.Rows[index].UserId = nil
		view.Rows[index].Frame.Visible = false
	end
	view.ListEmpty.Visible = count == 0
end

local function renderPopup()
	local inviter: number? = nil
	for _, userId in state.Invites do
		if isWaiting(receivedAt, userId) then
			inviter = userId
			break
		end
	end
	if inviter == nil then
		shownInvite = nil
		popup.Frame.Visible = false
		return
	end
	popup.Name.Text = nameOf(inviter)
	local since = receivedAt[inviter]
	if inviter == shownInvite and since == shownSince then
		return
	end
	shownInvite, shownSince = inviter, since
	PartyView.setPicture(popup.Picture, inviter)
	local left = math.max(TIMEOUT - (os.clock() - since), 0)
	popup.Time.Size = UDim2.fromScale(left / TIMEOUT, 1)
	TweenService:Create(popup.Time, TweenInfo.new(left, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(0, 1) })
		:Play()
	if not popup.Frame.Visible then
		popup.Frame.Position = UDim2.fromOffset(0, -240)
		popup.Frame.Visible = true
		TweenService:Create(popup.Frame, SLIDE, { Position = UDim2.fromOffset(0, 0) }):Play()
	end
	-- Sunucu süresi dolan daveti ayrıca bildirmez.
	task.delay(left + 0.05, renderPopup)
end

local function render()
	local order = seatOrder()
	local inParty = #state.Members > 0
	view.Toggle.Text = Text.Format("UI.Party.Toggle", #order, MAX)
	view.Count.Text = Text.Format("UI.Party.Count", #order, MAX)
	for index, tile in view.Faces do
		local userId = if inParty then order[index] else nil
		tile.Frame.Visible = userId ~= nil
		PartyView.setPicture(UiBuild.get(tile.Frame, "PictureImage") :: ImageLabel, userId)
	end
	renderCards(order)
	renderList()
	view.QuickJoin.Visible = isLeaderOrSolo()
	view.Hint.Visible = not isLeaderOrSolo()
	view.Leave.Visible = inParty
	renderPopup()
end

local function inviteFriends()
	local ok, canSend = pcall(function()
		return SocialService:CanSendGameInviteAsync(localPlayer)
	end)
	if ok and canSend then
		pcall(function()
			SocialService:PromptGameInvite(localPlayer)
		end)
	end
end

local function answer(action: string)
	local inviter = shownInvite
	if inviter then
		request(action, inviter)
		receivedAt[inviter] = nil -- sunucunun cevabını beklemeden kapanır
		renderPopup()
	end
end

local function bind()
	gui = UiBuild.screen("PartyGui", {}, function(screen)
		view = PartyView.build(screen)
	end, { Enabled = false })
	popupGui = UiBuild.screen("PartyInviteGui", {}, function(screen)
		popup = PartyView.buildPopup(screen)
	end, { Enabled = false, DisplayOrder = POPUP_ORDER })

	local root = view.Screen.Root
	FullScreen.Bind(gui, root)
	local stepping: RBXScriptConnection? = nil
	root:GetPropertyChangedSignal("Visible"):Connect(function()
		if stepping then
			stepping:Disconnect()
			stepping = nil
		end
		render()
		if root.Visible then
			stepping = RunService.PreSimulation:Connect(function(delta)
				PartyView.step(view.Cards, delta)
			end)
		end
	end)
	view.Toggle.Activated:Connect(function()
		root.Visible = true
	end)
	view.Screen.Close.Activated:Connect(function()
		root.Visible = false
	end)
	for _, card in view.Cards do
		card.Kick.Activated:Connect(function()
			if card.UserId then
				request("Kick", card.UserId)
			end
		end)
	end
	view.Friends.Activated:Connect(inviteFriends)
	view.QuickJoin.Activated:Connect(function()
		root.Visible = false -- oyuncu odaya ışınlanır
		request("QuickJoin")
	end)
	view.Leave.Activated:Connect(function()
		request("Leave")
	end)
	popup.Accept.Activated:Connect(function()
		answer("Accept")
	end)
	popup.Decline.Activated:Connect(function()
		answer("Decline")
	end)
end

local function updateRole()
	local lobby = ReplicatedStorage:GetAttribute("ServerRole") == "Lobby"
	if not lobby then
		view.Screen.Root.Visible = false
	end
	gui.Enabled = lobby
	popupGui.Enabled = lobby
end

-- Test için: son parti durumu ve ekranın görünen hali.
function PartyController.GetState(_self: typeof(PartyController)): { [string]: any }
	local names = {}
	for _, card in view.Cards do
		if card.Tile.Frame.Visible then
			table.insert(names, card.Name.Text)
		end
	end
	return {
		Enabled = gui.Enabled,
		Open = view.Screen.Root.Visible,
		Leader = state.Leader,
		Members = state.Members,
		Invites = state.Invites,
		Shown = names,
		PopupVisible = popup.Frame.Visible,
		PopupText = `{popup.Name.Text} {popup.Text.Text}`,
	}
end

local function receive(incoming: any)
	if type(incoming) ~= "table" then
		return
	end
	state = {
		Leader = incoming.Leader,
		Members = if type(incoming.Members) == "table" then incoming.Members else {},
		Invites = if type(incoming.Invites) == "table" then incoming.Invites else {},
	}
	for userId in receivedAt do
		if table.find(state.Invites, userId) == nil then
			receivedAt[userId] = nil
		end
	end
	for _, userId in state.Invites do
		-- Sunucu sadece geçerli davetleri yollar: burada süresi dolmuş görünen davet yenilenmiştir.
		if not isWaiting(receivedAt, userId) then
			receivedAt[userId] = os.clock()
		end
	end
	for _, userId in state.Members do
		sentAt[userId] = nil
	end
	render()
end

function PartyController:Init()
	bind()
	Remotes.PartyState.OnClientEvent:Connect(receive)
	ReplicatedStorage:GetAttributeChangedSignal("ServerRole"):Connect(updateRole)
	Players.PlayerAdded:Connect(renderList)
	Players.PlayerRemoving:Connect(function(player)
		sentAt[player.UserId] = nil
		task.defer(renderList)
	end)
	Text.OnChanged(render)
	updateRole()
	render()
end

function PartyController:Start() end

return PartyController
