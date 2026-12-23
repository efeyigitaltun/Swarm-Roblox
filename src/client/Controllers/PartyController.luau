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
local DesignKit = require(script.Parent.Parent.Util.DesignKit)
local UiBuild = require(script.Parent.Parent.Util.UiBuild)

local make, button = UiBuild.make, UiBuild.button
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
local panelOpen = false
local toggleButton: TextButton? = nil -- sadece yeni tasarımda: panel açılıp kapanır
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

-- Oyuncunun yüzü (Roblox'un hazır görseli).
local function setPicture(target: Instance, userId: number?)
	local picture = UiBuild.find(target, "PictureImage")
	if picture and picture:IsA("ImageLabel") then
		local image = if userId and userId > 0 then `rbxthumb://type=AvatarHeadShot&id={userId}&w=100&h=100` else ""
		if picture.Image ~= image then
			picture.Image = image
		end
	end
end

local function render()
	local members = state.Members
	for i, frame in memberFrames do
		local userId = members[i]
		local shownId = userId or (if i == 1 then localPlayer.UserId else nil) -- partisizken ilk satır kendisi
		local card = UiBuild.find(frame, "CardImage")
		if card and card:IsA("GuiObject") then
			-- Yeni tasarım: boş yerler de görünür, lider taçla gösterilir.
			frame.Visible = true
			card.Visible = shownId ~= nil
			setPicture(card, shownId)
			local crown = UiBuild.find(card, "CrownImage")
			if crown and crown:IsA("GuiObject") then
				crown.Visible = userId ~= nil and userId == state.Leader
			end
		else
			frame.Visible = shownId ~= nil
		end
		local face = UiBuild.find(gui, `ToggleFrame/Face{i}`)
		if face and face:IsA("GuiObject") then
			face.Visible = userId ~= nil and not panelOpen
			setPicture(face, userId)
		end
		local nameLabel = UiBuild.get(frame, "NameLabel") :: TextLabel
		local kick = UiBuild.get(frame, "KickButton") :: GuiButton
		if userId == nil then
			nameLabel.Text = if i == 1 then localPlayer.DisplayName else ""
			kick.Visible = false
		else
			nameLabel.Text = if userId == state.Leader and card == nil
				then Text.Format("UI.Party.Leader", nameOf(userId))
				else nameOf(userId)
			kick.Visible = state.Leader == localPlayer.UserId and userId ~= localPlayer.UserId
		end
	end
	inviteButton.Visible = isLeaderOrSolo() and #members < MAX
	leaveButton.Visible = #members > 0
	hintLabel.Visible = not isLeaderOrSolo()
	if toggleButton then
		toggleButton.Text = Text.Format("UI.Party.Count", math.max(#members, 1), MAX)
	end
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
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local kit = DesignKit.new()
	local at, image = DesignKit.at, DesignKit.image
	local red = Color3.fromRGB(54, 3, 18)

	-- Kapalıyken: simge, kişi sayısı ve partidekilerin yüzleri.
	local closed = kit.group(screen, "ToggleFrame", "Left", 150, 200, at(28, 96, 1), at(12, 48, 0.6))
	local toggle = kit.button(closed, "ToggleButton", "ui_lobby_toggle", 0, 0, 96, 96)
	image(toggle, "ui_lobby_icon_team", 12, 1, 72)
	kit.mirror(toggle, kit.text(toggle, "TitleLabel", 48, 76, 22, { Width = 84, Phone = 26 }))
	for i = 1, MAX do
		local face =
			image(closed, if i == 1 then "ui_lobby_avatar_1" else "ui_lobby_avatar_2", 104, 2 + (i - 1) * 48, 42)
		face.Name = `Face{i}`
		face.Visible = false
		local picture = DesignKit.icon(face, 4, 4, 34)
		picture.Name = "PictureImage"
	end

	local frame = kit.group(screen, "OpenFrame", "Left", 436, 600, at(14, 83, 1), at(10, 36, 0.566))
	local party = DesignKit.frame(frame, "PartyFrame", 0, 0, 436, 600)
	party.Visible = false
	image(party, "ui_lobby_panel", 22, 37, 380, 560).Active = true
	image(party, "ui_lobby_ribbon", 0, 19, 424, 82)
	kit.text(party, "TitleLabel", 212, 51, 28, { Width = 300, Ink = Color3.fromRGB(28, 7, 69), Phone = 32 })
	local close = kit.button(party, "CloseButton", "ui_lobby_close", 388, 0, 48, 48, 14)
	image(close, "ui_lobby_icon_close", 11, 7, 26)
	local members = DesignKit.frame(party, "MembersFrame", 56, 109, 312, 200)
	for i = 1, MAX do
		local row = DesignKit.frame(members, `Member{i}Frame`, 0, (i - 1) * 51, 312, 46)
		image(row, "ui_lobby_slot_empty", 0, 0, 312, 46).Name = "EmptyImage"
		local card = image(row, if i == 1 then "ui_lobby_card_leader" else "ui_lobby_card_member", 0, 0, 312, 46)
		card.Name = "CardImage"
		image(card, if i == 1 then "ui_lobby_avatar_1" else "ui_lobby_avatar_2", 2, 2, 42)
		DesignKit.icon(card, 6, 6, 34).Name = "PictureImage"
		image(card, "ui_lobby_icon_crown", 270, 5, 34).Name = "CrownImage"
		kit.text(row, "NameLabel", 57, 22, 19, { Align = "Left", Width = 206, Phone = 23 })
		local kick = kit.button(row, "KickButton", "ui_lobby_kick", 269, 5, 36, 36, 6)
		image(kick, "ui_lobby_icon_close", 8, 5, 20)
		kick.ZIndex = 4
	end
	for i, item in
		{
			{ "InviteButton", "invite", 22, Color3.fromRGB(8, 26, 74) },
			{ "InviteFriendsButton", "friends", 18, Color3.fromRGB(28, 7, 69) },
			{ "QuickJoinButton", "quickjoin", 22, Color3.fromRGB(4, 44, 22) },
			{ "LeaveButton", "leave", 22, red },
		} :: { { any } }
	do
		local key = if item[2] == "friends" then "invitefriends" else item[2]
		local object = kit.button(party, item[1], `ui_lobby_btn_{key}`, 56, 326 + (i - 1) * 65, 312, 56)
		image(object, `ui_lobby_icon_{item[2]}`, 1, -3, 56)
		kit.mirror(
			object,
			kit.text(object, "TitleLabel", 170, 25, item[3], { Width = 200, Ink = item[4], Phone = item[3] + 4 })
		)
	end
	-- Üye davet edemez: ipucu "Davet et" düğmesinin yerinde durur.
	kit.text(party, "HintLabel", 212, 352, 17, { Width = 300, Plain = true, Color = DesignKit.CREAM, Phone = 21 })

	-- Davet edilecek oyuncular.
	local listFrame = kit.group(screen, "ListGroup", "Left", 300, 400, at(456, 116, 1), at(262, 56, 0.566))
	local list = DesignKit.panel(listFrame, 0, 0, 300, 400)
	list.Name = "PlayerListFrame"
	list.Visible = false
	local scroll = make("ScrollingFrame", {
		Name = "EntriesFrame",
		Position = UDim2.fromOffset(26, 28),
		Size = UDim2.fromOffset(252, 344),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 5,
		ScrollBarImageColor3 = DesignKit.YELLOW,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
	}, list) :: ScrollingFrame
	make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, scroll)
	local entry = button("EntryButton", scroll, "", {
		Size = UDim2.new(1, -12, 0, 46),
		BackgroundColor3 = Color3.fromRGB(93, 72, 176),
		FontFace = DesignKit.HEAVY,
		TextScaled = false,
		TextSize = 17,
		TextWrapped = true,
	})
	make("UIStroke", {
		Color = DesignKit.INK,
		Thickness = 2,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, entry)

	-- Gelen davet.
	local inviteFrame = kit.group(screen, "InviteGroup", "Center", 480, 190, at(720, 110, 1), at(290, 50, 0.55))
	local invite = DesignKit.panel(inviteFrame, 0, 0, 480, 190)
	invite.Name = "InvitePopupFrame"
	invite.Visible = false
	kit.text(invite, "InviteLabel", 240, 62, 21, { Width = 410, Phone = 25 })
	for i, item in
		{ { "AcceptButton", "green", Color3.fromRGB(4, 44, 22) }, { "DeclineButton", "red", red } } :: { { any } }
	do
		local object = kit.button(invite, item[1], `ui_inv_wide_{item[2]}`, 34 + (i - 1) * 212, 104, 200, 52)
		kit.mirror(object, kit.text(object, "TitleLabel", 100, 23, 20, { Width = 170, Ink = item[3], Phone = 24 }))
	end

	kit.follow(screen)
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

	local toggle, close = UiBuild.find(gui, "ToggleButton"), UiBuild.find(gui, "PartyFrame/CloseButton")
	if toggle and toggle:IsA("TextButton") and close and close:IsA("GuiButton") then
		local partyFrame = get(gui, "PartyFrame") :: GuiObject
		toggleButton = toggle
		local function setOpen(open: boolean)
			partyFrame.Visible = open
			toggle.Visible = not open
			panelOpen = open
			playerList.Visible = false
			render()
		end
		toggle.Activated:Connect(function()
			setOpen(true)
		end)
		close.Activated:Connect(function()
			setOpen(false)
		end)
	end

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
	Text.OnChanged(function()
		render()
		if playerList.Visible then
			openPlayerList()
		end
	end)
	updateRole()
	render()
end

function PartyController:Start() end

return PartyController
