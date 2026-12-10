--!strict
-- Lobide parti paneli (yer tutucu UI; Kişi 3'ün tasarımı gelince aynı adlarla değiştirilir).
--
--   PartyGui > PartyFrame > TitleLabel, MembersFrame > Member{i}Frame (NameLabel, KickButton),
--              InviteButton, InviteFriendsButton, QuickJoinButton, LeaveButton, HintLabel
--   PartyGui > PlayerListFrame > (açılınca) Player_<UserId>Button
--   PartyGui > InvitePopupFrame > InviteLabel, AcceptButton, DeclineButton
--
-- İstemci sadece istek gönderir: PartyRequest:FireServer(eylem, hedefUserId). Durum sunucudan gelir.
-- Panel sadece lobi sunucusunda görünür.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Text = require(ReplicatedStorage.Shared.Localization.Text)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)

local make, label, button = UiBuild.make, UiBuild.label, UiBuild.button
local MAX = Config.Lobby.MaxPlayers

type State = { Leader: number?, Members: { number }, Invites: { number } }

local PartyController = {}

local localPlayer = Players.LocalPlayer :: Player
local gui: ScreenGui
local memberFrames: { Frame } = {}
local inviteButton: TextButton
local leaveButton: TextButton
local hintLabel: TextLabel
local playerList: ScrollingFrame
local popup: Frame
local popupLabel: TextLabel
local state: State = { Leader = nil, Members = {}, Invites = {} }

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

local function render()
	local members = state.Members
	for i, frame in memberFrames do
		local userId = members[i]
		frame.Visible = userId ~= nil or (i == 1 and #members == 0)
		local nameLabel = frame:FindFirstChild("NameLabel") :: TextLabel
		local kick = frame:FindFirstChild("KickButton") :: TextButton
		if userId == nil then
			nameLabel.Text = if i == 1 then Text.Get("UI.Party.Solo") else ""
			kick.Visible = false
		else
			nameLabel.Text = if userId == state.Leader
				then Text.Format("UI.Party.Leader", nameOf(userId))
				else nameOf(userId)
			kick.Visible = state.Leader == localPlayer.UserId and userId ~= localPlayer.UserId
		end
	end
	inviteButton.Visible = isLeaderOrSolo() and #members < MAX
	leaveButton.Visible = #members > 0
	hintLabel.Visible = not isLeaderOrSolo()
	local inviter = state.Invites[1]
	popup.Visible = inviter ~= nil
	if inviter then
		popupLabel.Text = Text.Format("UI.Party.InviteReceived", nameOf(inviter))
	end
end

local function openPlayerList()
	for _, child in playerList:GetChildren() do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	local count = 0
	for _, player in Players:GetPlayers() do
		if player ~= localPlayer and not table.find(state.Members, player.UserId) then
			count += 1
			local entry = button(`Player_{player.UserId}Button`, playerList, player.DisplayName, {
				Size = UDim2.new(1, -8, 0, 32),
				LayoutOrder = count,
			})
			local userId = player.UserId
			entry.Activated:Connect(function()
				request("Invite", userId)
				playerList.Visible = false
			end)
		end
	end
	if count == 0 then
		local empty = button("EmptyButton", playerList, Text.Get("UI.Party.NoPlayers"), {
			Size = UDim2.new(1, -8, 0, 32),
		})
		empty.Activated:Connect(function()
			playerList.Visible = false
		end)
	end
	playerList.Visible = true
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

local function build()
	gui = make(
		"ScreenGui",
		{ Name = "PartyGui", ResetOnSpawn = false, Enabled = false },
		localPlayer:WaitForChild("PlayerGui")
	)
	local frame = make("Frame", {
		Name = "PartyFrame",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		Size = UDim2.fromOffset(220, 330),
		BackgroundColor3 = UiBuild.PANEL,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
	}, gui) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 8) }, frame)
	make("UIPadding", {
		PaddingTop = UDim.new(0, 8),
		PaddingBottom = UDim.new(0, 8),
		PaddingLeft = UDim.new(0, 8),
		PaddingRight = UDim.new(0, 8),
	}, frame)
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, frame)
	label("TitleLabel", frame, { Size = UDim2.new(1, 0, 0, 26), Text = Text.Get("UI.Party.Title"), LayoutOrder = 1 })
	local members = make("Frame", {
		Name = "MembersFrame",
		Size = UDim2.new(1, 0, 0, MAX * 30),
		BackgroundTransparency = 1,
		LayoutOrder = 2,
	}, frame)
	make("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, members)
	for i = 1, MAX do
		local row = make("Frame", {
			Name = `Member{i}Frame`,
			Size = UDim2.new(1, 0, 0, 28),
			BackgroundTransparency = 1,
			LayoutOrder = i,
		}, members) :: Frame
		label("NameLabel", row, { Size = UDim2.fromScale(0.72, 1), TextXAlignment = Enum.TextXAlignment.Left })
		local kick = button("KickButton", row, Text.Get("UI.Party.Kick"), {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.fromScale(0.26, 1),
			Visible = false,
		})
		kick.Activated:Connect(function()
			local userId = state.Members[i]
			if userId then
				request("Kick", userId)
			end
		end)
		memberFrames[i] = row
	end
	local size = UDim2.new(1, 0, 0, 34)
	inviteButton = button("InviteButton", frame, Text.Get("UI.Party.Invite"), { Size = size, LayoutOrder = 3 })
	inviteButton.Activated:Connect(openPlayerList)
	local friends =
		button("InviteFriendsButton", frame, Text.Get("UI.Party.InviteFriends"), { Size = size, LayoutOrder = 4 })
	friends.Activated:Connect(inviteFriends)
	local quick = button("QuickJoinButton", frame, Text.Get("UI.Party.QuickJoin"), {
		Size = size,
		LayoutOrder = 5,
		BackgroundColor3 = UiBuild.ACCENT,
	})
	quick.Activated:Connect(function()
		request("QuickJoin")
	end)
	leaveButton = button("LeaveButton", frame, Text.Get("UI.Party.Leave"), { Size = size, LayoutOrder = 6 })
	leaveButton.Activated:Connect(function()
		request("Leave")
	end)
	hintLabel = label("HintLabel", frame, {
		Size = UDim2.new(1, 0, 0, 34),
		Text = Text.Get("UI.Party.FollowLeader"),
		Font = Enum.Font.Gotham,
		LayoutOrder = 7,
	})

	playerList = make("ScrollingFrame", {
		Name = "PlayerListFrame",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 240, 0.5, 0),
		Size = UDim2.fromOffset(220, 260),
		BackgroundColor3 = UiBuild.PANEL,
		BorderSizePixel = 0,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Visible = false,
	}, gui)
	make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, playerList)

	popup = make("Frame", {
		Name = "InvitePopupFrame",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 60),
		Size = UDim2.fromOffset(320, 100),
		BackgroundColor3 = UiBuild.PANEL,
		BorderSizePixel = 0,
		Visible = false,
	}, gui)
	make("UICorner", { CornerRadius = UDim.new(0, 8) }, popup)
	popupLabel = label("InviteLabel", popup, { Position = UDim2.fromOffset(10, 6), Size = UDim2.new(1, -20, 0, 40) })
	local accept = button("AcceptButton", popup, Text.Get("UI.Party.Accept"), {
		Position = UDim2.new(0, 10, 1, -44),
		Size = UDim2.new(0.5, -15, 0, 36),
		BackgroundColor3 = UiBuild.ACCENT,
	})
	local decline = button("DeclineButton", popup, Text.Get("UI.Party.Decline"), {
		Position = UDim2.new(0.5, 5, 1, -44),
		Size = UDim2.new(0.5, -15, 0, 36),
	})
	accept.Activated:Connect(function()
		local inviter = state.Invites[1]
		if inviter then
			request("Accept", inviter)
		end
	end)
	decline.Activated:Connect(function()
		local inviter = state.Invites[1]
		if inviter then
			request("Decline", inviter)
		end
	end)
end

local function updateRole()
	gui.Enabled = ReplicatedStorage:GetAttribute("ServerRole") == "Lobby"
end

-- Test için: son parti durumu ve panelin görünen hali.
function PartyController.GetState(_self: typeof(PartyController)): { [string]: any }
	local names = {}
	for _, frame in memberFrames do
		if frame.Visible then
			table.insert(names, (frame:FindFirstChild("NameLabel") :: TextLabel).Text)
		end
	end
	return {
		Enabled = gui.Enabled,
		Leader = state.Leader,
		Members = state.Members,
		Invites = state.Invites,
		Shown = names,
		PopupVisible = popup.Visible,
		PopupText = popupLabel.Text,
	}
end

function PartyController:Init()
	build()
	Remotes.PartyState.OnClientEvent:Connect(function(incoming: any)
		if type(incoming) ~= "table" then
			return
		end
		state = {
			Leader = incoming.Leader,
			Members = if type(incoming.Members) == "table" then incoming.Members else {},
			Invites = if type(incoming.Invites) == "table" then incoming.Invites else {},
		}
		render()
	end)
	ReplicatedStorage:GetAttributeChangedSignal("ServerRole"):Connect(updateRole)
	updateRole()
	render()
end

function PartyController:Start() end

return PartyController
