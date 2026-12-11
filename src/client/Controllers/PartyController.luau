--!strict
-- Lobide parti paneli. Kişi 3'ün tasarımı assets/UI/PartyGui altındaysa o kullanılır, yoksa yer
-- tutucu (Util/UiBuild, docs/UI-sozlesmesi.md). Sözleşme:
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
local memberFrames: { GuiObject } = {}
local inviteButton: GuiButton
local leaveButton: GuiButton
local hintLabel: TextLabel
local playerList: GuiObject
local listParent: Instance -- oyuncu düğmelerinin eklendiği yer
local entryTemplate: TextButton? = nil
local popup: GuiObject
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
		local nameLabel = UiBuild.get(frame, "NameLabel") :: TextLabel
		local kick = UiBuild.get(frame, "KickButton") :: GuiButton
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
	for _, child in listParent:GetChildren() do
		if child:GetAttribute("PartyEntry") then
			child:Destroy()
		end
	end
	local function entry(name: string, text: string, order: number): GuiButton
		local made: TextButton
		if entryTemplate then
			made = entryTemplate:Clone()
			made.Name = name
			made.Text = text
			made.LayoutOrder = order
			made.Visible = true
			made.Parent = listParent
		else
			made = button(name, listParent, text, { Size = UDim2.new(1, -8, 0, 32), LayoutOrder = order })
		end
		made:SetAttribute("PartyEntry", true)
		return made
	end
	local count = 0
	for _, player in Players:GetPlayers() do
		if player ~= localPlayer and not table.find(state.Members, player.UserId) then
			count += 1
			local userId = player.UserId
			entry(`Player_{userId}Button`, player.DisplayName, count).Activated:Connect(function()
				request("Invite", userId)
				playerList.Visible = false
			end)
		end
	end
	if count == 0 then
		entry("EmptyButton", Text.Get("UI.Party.NoPlayers"), 1).Activated:Connect(function()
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

local SPEC: UiBuild.Spec = {
	PartyFrame = "GuiObject",
	["PartyFrame/TitleLabel"] = "TextLabel",
	["PartyFrame/InviteButton"] = "GuiButton",
	["PartyFrame/InviteFriendsButton"] = "GuiButton",
	["PartyFrame/QuickJoinButton"] = "GuiButton",
	["PartyFrame/LeaveButton"] = "GuiButton",
	["PartyFrame/HintLabel"] = "TextLabel",
	PlayerListFrame = "GuiObject", -- açılınca içine oyuncu düğmeleri eklenir
	InvitePopupFrame = "GuiObject",
	["InvitePopupFrame/InviteLabel"] = "TextLabel",
	["InvitePopupFrame/AcceptButton"] = "GuiButton",
	["InvitePopupFrame/DeclineButton"] = "GuiButton",
}
for i = 1, MAX do
	SPEC[`Member{i}Frame`] = "GuiObject"
	SPEC[`Member{i}Frame/NameLabel`] = "TextLabel"
	SPEC[`Member{i}Frame/KickButton`] = "GuiButton"
end

local function placeholder(screen: ScreenGui)
	local frame = make("Frame", {
		Name = "PartyFrame",
		-- Sol üst: telefonda sol alttaki hareket çubuğunun üstüne binmesin.
		Position = UDim2.fromOffset(10, 10),
		Size = UDim2.fromOffset(220, 330),
		BackgroundColor3 = UiBuild.PANEL,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
	}, screen) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 8) }, frame)
	make("UIPadding", {
		PaddingTop = UDim.new(0, 8),
		PaddingBottom = UDim.new(0, 8),
		PaddingLeft = UDim.new(0, 8),
		PaddingRight = UDim.new(0, 8),
	}, frame)
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, frame)
	UiBuild.fitHeight(frame)
	label("TitleLabel", frame, { Size = UDim2.new(1, 0, 0, 26), LayoutOrder = 1 })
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
		button("KickButton", row, "", {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.fromScale(0.26, 1),
			Visible = false,
		})
	end
	local size = UDim2.new(1, 0, 0, 34)
	button("InviteButton", frame, "", { Size = size, LayoutOrder = 3 })
	button("InviteFriendsButton", frame, "", { Size = size, LayoutOrder = 4 })
	button("QuickJoinButton", frame, "", { Size = size, LayoutOrder = 5, BackgroundColor3 = UiBuild.ACCENT })
	button("LeaveButton", frame, "", { Size = size, LayoutOrder = 6 })
	label("HintLabel", frame, { Size = UDim2.new(1, 0, 0, 34), Font = Enum.Font.Gotham, LayoutOrder = 7 })

	local list = make("ScrollingFrame", {
		Name = "PlayerListFrame",
		Position = UDim2.fromOffset(240, 10),
		Size = UDim2.fromOffset(220, 260),
		BackgroundColor3 = UiBuild.PANEL,
		BorderSizePixel = 0,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Visible = false,
	}, screen) :: ScrollingFrame
	make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, list)
	UiBuild.fitHeight(list)

	local invite = make("Frame", {
		Name = "InvitePopupFrame",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 60),
		Size = UDim2.fromOffset(320, 100),
		BackgroundColor3 = UiBuild.PANEL,
		BorderSizePixel = 0,
		Visible = false,
	}, screen) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 8) }, invite)
	UiBuild.fitHeight(invite)
	label("InviteLabel", invite, { Position = UDim2.fromOffset(10, 6), Size = UDim2.new(1, -20, 0, 40) })
	button("AcceptButton", invite, "", {
		Position = UDim2.new(0, 10, 1, -44),
		Size = UDim2.new(0.5, -15, 0, 36),
		BackgroundColor3 = UiBuild.ACCENT,
	})
	button("DeclineButton", invite, "", {
		Position = UDim2.new(0.5, 5, 1, -44),
		Size = UDim2.new(0.5, -15, 0, 36),
	})
end

local function bind()
	gui = UiBuild.screen("PartyGui", SPEC, placeholder, { Enabled = false })
	local get = UiBuild.get
	UiBuild.setTexts(gui, {
		["PartyFrame/TitleLabel"] = "UI.Party.Title",
		["PartyFrame/InviteButton"] = "UI.Party.Invite",
		["PartyFrame/InviteFriendsButton"] = "UI.Party.InviteFriends",
		["PartyFrame/QuickJoinButton"] = "UI.Party.QuickJoin",
		["PartyFrame/LeaveButton"] = "UI.Party.Leave",
		["PartyFrame/HintLabel"] = "UI.Party.FollowLeader",
		["InvitePopupFrame/AcceptButton"] = "UI.Party.Accept",
		["InvitePopupFrame/DeclineButton"] = "UI.Party.Decline",
	})
	for i = 1, MAX do
		local row = get(gui, `Member{i}Frame`) :: GuiObject
		UiBuild.setTexts(row, { KickButton = "UI.Party.Kick" })
		local kick = get(row, "KickButton") :: GuiButton
		kick.Visible = false
		kick.Activated:Connect(function()
			local userId = state.Members[i]
			if userId then
				request("Kick", userId)
			end
		end)
		memberFrames[i] = row
	end
	inviteButton = get(gui, "PartyFrame/InviteButton")
	inviteButton.Activated:Connect(openPlayerList);
	(get(gui, "PartyFrame/InviteFriendsButton") :: GuiButton).Activated:Connect(inviteFriends);
	(get(gui, "PartyFrame/QuickJoinButton") :: GuiButton).Activated:Connect(function()
		request("QuickJoin")
	end)
	leaveButton = get(gui, "PartyFrame/LeaveButton")
	leaveButton.Activated:Connect(function()
		request("Leave")
	end)
	hintLabel = get(gui, "PartyFrame/HintLabel")

	playerList = get(gui, "PlayerListFrame")
	playerList.Visible = false
	-- İsteğe bağlı satır şablonu: PlayerListFrame içinde "EntryButton" (TextButton) varsa kopyalanır.
	local entry = playerList:FindFirstChild("EntryButton", true)
	if entry and entry:IsA("TextButton") then
		entryTemplate = entry
		entry.Parent = nil
	end
	listParent = playerList:FindFirstChild("EntriesFrame", true) or playerList

	popup = get(gui, "InvitePopupFrame")
	popup.Visible = false
	popupLabel = get(gui, "InvitePopupFrame/InviteLabel");
	(get(gui, "InvitePopupFrame/AcceptButton") :: GuiButton).Activated:Connect(function()
		local inviter = state.Invites[1]
		if inviter then
			request("Accept", inviter)
		end
	end);
	(get(gui, "InvitePopupFrame/DeclineButton") :: GuiButton).Activated:Connect(function()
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
			table.insert(names, (UiBuild.get(frame, "NameLabel") :: TextLabel).Text)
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
	bind()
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
	Text.OnChanged(render)
	updateRole()
	render()
end

function PartyController:Start() end

return PartyController
