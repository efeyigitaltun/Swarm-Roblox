--!strict
-- Parti ekranının parçalarını kurar; mantık PartyController'da, yardımcılar Util/DesignKit.
--   PartyGui > ToggleFrame > ToggleButton, Face{i}Frame (lobideki düğme)
--   PartyGui > PartyFrame > ScreenFrame: solda Member{i}Frame (karakterli kartlar), sağda PlayersFrame (davet
--              edilecek oyuncular), altta InviteFriendsButton, QuickJoinButton, HintLabel, LeaveButton
--   PartyInviteGui > InviteGroup > InvitePopupFrame > NameLabel, InviteLabel, AcceptButton, DeclineButton, TimeFrame
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local IMAGES = require(ReplicatedStorage.Shared.Config.UiImages)
local Config = require(ReplicatedStorage.Shared.Config)
local CharacterCopy = require(script.Parent.CharacterCopy)
local DesignKit = require(script.Parent.DesignKit)
local EmoteMirror = require(script.Parent.EmoteMirror)
local UiBuild = require(script.Parent.UiBuild)

local make = UiBuild.make
local at, frame, image = DesignKit.at, DesignKit.frame, DesignKit.image
local WHITE = Color3.new(1, 1, 1)

-- Kartların rengi: parti sırası (ilk kart liderin).
local COLORS = { "Gold", "Blue", "Green", "Purple" }
local CARD_X, CARD_Y, CARD_W, CARD_H, CARD_STEP = 90, 176, 285, 610, 305
local LIST_X, LIST_W, ROW_H, ROW_STEP = 1340, 490, 86, 98

-- Karttaki karakter: kamera uzakta ve dar açılı; ayaklar kartın altından FEET kadar yukarıda.
local FIELD_OF_VIEW = 20
local VIEW_STUDS = 9.9 -- kartın yüksekliğine sığan boy (stud)
local FEET = 0.215
local TALLEST = 6.6 -- daha uzun karakterde (kanat, şapka) kamera uzaklaşır
local TURN = math.rad(8)

export type Card = {
	Frame: Frame,
	Tile: DesignKit.Tile,
	Empty: Frame,
	Name: TextLabel,
	Leader: TextLabel,
	Crown: ImageLabel,
	Kick: TextButton,
	UserId: number?, -- kartta karakteri duran oyuncu
	View: ViewportFrame?,
	Emote: EmoteMirror.Mirror?, -- oyuncunun attığı emote karttaki karakterde de oynar
}
export type Row = {
	Frame: Frame,
	Picture: ImageLabel,
	Name: TextLabel,
	Invite: TextButton,
	UserId: number?,
}
export type View = {
	Screen: DesignKit.Screen,
	Count: TextLabel,
	Toggle: TextButton,
	Faces: { DesignKit.Tile },
	Cards: { Card },
	ListTitle: TextLabel,
	ListEmpty: TextLabel,
	Friends: TextButton,
	QuickJoin: TextButton,
	Leave: TextButton,
	Hint: TextLabel,
	Row: (index: number) -> Row, -- yoksa kurar
	Rows: { Row },
}
export type Popup = {
	Frame: Frame,
	Picture: ImageLabel,
	Name: TextLabel,
	Text: TextLabel,
	Accept: TextButton,
	Decline: TextButton,
	Time: Frame,
}

local PartyView = {}

-- Yeni görsel henüz yüklenmediyse eskisi çizilir.
local function pick(key: string, fallback: string): string
	return if (IMAGES[key] or "") ~= "" then key else fallback
end

local function glyph(parent: Instance, key: string, x: number, y: number, w: number, h: number?): ImageLabel
	local object = image(parent, key, x, y, w, h)
	object.BackgroundTransparency = 1
	object.ScaleType = Enum.ScaleType.Fit
	return object
end

-- Oyuncunun yüzü renkli küçük kartta.
local function face(
	kit: DesignKit.Kit,
	parent: Instance,
	name: string,
	color: string,
	x: number,
	y: number,
	size: number
)
	local tile = kit.tile(parent, name, color, x, y, size, size, size * 0.24)
	tile.Dots.Visible = false
	tile.Edge.Visible = false
	local picture = DesignKit.icon(tile.Frame, 3, 3, size - 6)
	picture.Name = "PictureImage"
	make("UICorner", { CornerRadius = UDim.new(0, size * 0.2) }, picture)
	return tile, picture
end

function PartyView.setPicture(picture: ImageLabel, userId: number?)
	local id = if userId and userId > 0 then `rbxthumb://type=AvatarHeadShot&id={userId}&w=150&h=150` else ""
	if picture.Image ~= id then
		picture.Image = id
	end
end

local function clearCharacter(card: Card)
	if card.View then
		card.View:Destroy()
	end
	card.View, card.UserId, card.Emote = nil, nil, nil
end

-- Kartta oyuncunun karakteri durur (nil: silinir). Ekran kapalıyken bellekte karakter kalmaz.
function PartyView.setCharacter(card: Card, userId: number?)
	if card.UserId == userId then
		return
	end
	clearCharacter(card)
	if userId == nil then
		return
	end
	local view = make("ViewportFrame", {
		Name = "CharacterViewport",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 2,
		Ambient = Color3.fromRGB(196, 190, 220),
		LightColor = Color3.fromRGB(255, 247, 235),
		LightDirection = Vector3.new(0.4, -0.6, -1),
	}) :: ViewportFrame
	make("UICorner", { CornerRadius = UDim.new(0, 26) }, view)
	local world = make("WorldModel", {}, view) :: WorldModel
	local eye = make("Camera", { FieldOfView = FIELD_OF_VIEW }, view) :: Camera
	view.CurrentCamera = eye
	view.Parent = card.Tile.Frame
	card.View, card.UserId = view, userId

	local function show(copy: CharacterCopy.Copy)
		copy:Place(CFrame.Angles(0, math.pi + TURN, 0))
		local studs = VIEW_STUDS * math.max(copy.Height / TALLEST, 1)
		local distance = studs / 2 / math.tan(math.rad(FIELD_OF_VIEW / 2))
		eye.CFrame = CFrame.new(0, studs * (0.5 - FEET), distance)
		local owner = Players:GetPlayerByUserId(userId)
		card.Emote = if owner then EmoteMirror.new(owner, copy.Model) else nil
	end
	local player = Players:GetPlayerByUserId(userId)
	local copy = if player then CharacterCopy.new(player, world) else nil
	if copy then
		show(copy)
	elseif userId > 0 then
		-- Karakteri yok ya da düşmüş: avatarı yüklenir.
		task.spawn(function()
			local loaded = CharacterCopy.fetch(userId, world)
			if loaded and card.View == view then
				show(loaded)
			elseif loaded then
				loaded:Destroy()
			end
		end)
	end
end

-- Ekran açıkken her karede (PreSimulation): emote atan üyenin kartı aynısını oynar.
function PartyView.step(cards: { Card }, delta: number)
	for _, card in cards do
		if card.Emote then
			EmoteMirror.step(card.Emote, delta, false)
		end
	end
end

local function buildCard(kit: DesignKit.Kit, panel: Frame, index: number): Card
	local object = frame(panel, `Member{index}Frame`, CARD_X + (index - 1) * CARD_STEP, CARD_Y, CARD_W, CARD_H)
	local ink = DesignKit.TILE_COLORS[COLORS[index]].Ink

	-- Boş yer: soluk bir oyuncu gölgesi.
	local empty = kit.slate(object, "EmptyFrame", 0, 0, CARD_W, CARD_H, 26)
	kit.border(empty, WHITE, 4).Transparency = 0.8
	local function shape(name: string, x: number, y: number, w: number, h: number, radius: number)
		local part = frame(empty, name, x, y, w, h)
		part.BackgroundColor3 = WHITE
		part.BackgroundTransparency = 0.89
		make("UICorner", { CornerRadius = UDim.new(0, radius) }, part)
	end
	shape("HeadFrame", CARD_W / 2 - 33, 170, 66, 66, 16)
	shape("BodyFrame", CARD_W / 2 - 62, 248, 124, 100, 32)
	UiBuild.setText(
		kit.text(
			empty,
			"EmptyLabel",
			CARD_W / 2,
			CARD_H - 74,
			26,
			{ Width = 250, Color = DesignKit.LILAC, Clean = true }
		),
		"UI.Party.EmptySeat"
	)

	local tile = kit.tile(object, "TileFrame", COLORS[index], 0, 0, CARD_W, CARD_H, 26)
	local shade = frame(tile.Frame, "FootFrame", 0, CARD_H - 200, CARD_W, 200)
	shade.BackgroundColor3 = ink
	shade.BackgroundTransparency = 0
	shade.ZIndex = 3
	make("UICorner", { CornerRadius = UDim.new(0, 26) }, shade)
	make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0.1) }, shade)
	tile.Edge.ZIndex = 4
	local name = kit.text(tile.Frame, "NameLabel", CARD_W / 2, CARD_H - 74, 34, { Width = CARD_W - 36, Ink = ink })
	name.ZIndex = 5
	local leader = kit.text(
		tile.Frame,
		"LeaderLabel",
		CARD_W / 2,
		CARD_H - 34,
		20,
		{ Width = 240, Color = DesignKit.YELLOW, Clean = true }
	)
	leader.ZIndex = 5
	UiBuild.setText(leader, "UI.Party.LeaderTag")
	local crown = glyph(tile.Frame, "ui_i_crown", CARD_W / 2 - 42, -46, 84)
	crown.ZIndex = 6

	local kick = make("TextButton", {
		Name = "KickButton",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = DesignKit.SLATE,
		BackgroundTransparency = 0.25,
		Position = UDim2.fromOffset(CARD_W - 42, 42),
		Size = UDim2.fromOffset(54, 54),
		Text = "",
		ZIndex = 7,
	}, tile.Frame) :: TextButton
	make("UICorner", { CornerRadius = UDim.new(0, 17) }, kick)
	glyph(kick, "ui_g_close", 15, 15, 24)
	DesignKit.hover(kick)
	return {
		Frame = object,
		Tile = tile,
		Empty = empty,
		Name = name,
		Leader = leader,
		Crown = crown,
		Kick = kick,
		UserId = nil,
		View = nil,
		Emote = nil,
	}
end

-- Lobinin sol üstündeki düğme (sağ menünün büyük düğmeleri gibi) ve partidekilerin yüzleri.
local function buildToggle(kit: DesignKit.Kit, screen: ScreenGui): (TextButton, { DesignKit.Tile })
	local holder = kit.group(screen, "ToggleFrame", "Left", 290, 140, at(28, 100, 1), at(12, 48, 0.546))
	local toggle = make("TextButton", {
		Name = "ToggleButton",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(70, 68),
		Size = UDim2.fromOffset(140, 136),
		Text = "",
		TextTransparency = 1,
	}, holder) :: TextButton
	kit.tile(toggle, "Card", "Indigo", 4, 4, 132, 128)
	glyph(toggle, pick("ui_i_party", "ui_lobby_icon_team"), 20, -10, 100).ZIndex = 2
	kit.mirror(
		toggle,
		kit.text(toggle, "TitleLabel", 70, 108, 20, { Width = 116, Ink = DesignKit.TILE_COLORS.Indigo.Ink, Phone = 23 })
	)
	DesignKit.hover(toggle)
	local faces: { DesignKit.Tile } = {}
	for index = 1, Config.Lobby.MaxPlayers do
		local column, row = (index - 1) // 2, (index - 1) % 2
		faces[index] =
			face(kit, holder, `Face{index}Frame`, COLORS[index] or "Grey", 154 + column * 68, 7 + row * 68, 54)
		faces[index].Frame.Visible = false
	end
	return toggle, faces
end

function PartyView.build(screen: ScreenGui): View
	local kit = DesignKit.new(1.15)
	local base = kit.screen(screen, "PartyFrame")
	local panel = base.Panel
	local toggle, faces = buildToggle(kit, screen)
	UiBuild.setText(base.Title, "UI.Party.Title")
	local count = kit.text(base.Header, "CountLabel", 0, 0, 30, { Flow = true, Clean = true, Color = DesignKit.ACTIVE })
	count.LayoutOrder = 2

	local cards: { Card } = {}
	for index = 1, Config.Lobby.MaxPlayers do
		cards[index] = buildCard(kit, panel, index)
	end

	local box = kit.slate(panel, "PlayersFrame", LIST_X, CARD_Y, LIST_W, CARD_H, 26)
	local listTitle = kit.text(box, "ListTitleLabel", 26, 40, 26, { Align = "Left", Width = LIST_W - 52, Clean = true })
	UiBuild.setText(listTitle, "UI.Party.InThisLobby")
	local listEmpty = kit.text(
		box,
		"ListEmptyLabel",
		LIST_W / 2,
		CARD_H / 2,
		24,
		{ Width = LIST_W - 90, Lines = 2, Clean = true, Color = DesignKit.LILAC }
	)
	UiBuild.setText(listEmpty, "UI.Party.NoPlayers")
	local scroll = make("ScrollingFrame", {
		Name = "EntriesFrame",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(10, 76),
		Size = UDim2.fromOffset(LIST_W - 14, CARD_H - 92),
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = DesignKit.ACTIVE,
		ScrollBarImageTransparency = 0.3,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
	}, box) :: ScrollingFrame
	make("UIListLayout", {
		Padding = UDim.new(0, ROW_STEP - ROW_H),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, scroll)
	make("UIPadding", {
		PaddingLeft = UDim.new(0, 6),
		PaddingTop = UDim.new(0, 4),
		PaddingBottom = UDim.new(0, 8),
	}, scroll)

	local rows: { Row } = {}
	local function row(index: number): Row
		if rows[index] then
			return rows[index]
		end
		local width = LIST_W - 32
		local object = frame(scroll, `Player{index}Frame`, 0, 0, width, ROW_H)
		object.LayoutOrder = index
		object.BackgroundColor3 = WHITE
		object.BackgroundTransparency = 0.92
		make("UICorner", { CornerRadius = UDim.new(0, 18) }, object)
		local _, picture = face(kit, object, "FaceFrame", "Indigo", 14, 12, 62)
		local made: Row = {
			Frame = object,
			Picture = picture,
			Name = kit.text(object, "NameLabel", 94, 43, 24, { Align = "Left", Width = 160, Clean = true }),
			Invite = kit.soft(object, "InviteButton", "Green", width - 190, 14, 176, 58, 20),
			UserId = nil,
		}
		rows[index] = made
		kit.layout(screen) -- sonradan eklenen yazılar telefon boyunu alsın
		return made
	end

	local friends = kit.soft(panel, "InviteFriendsButton", "Purple", 90, 840, 520, 92, 30, {
		Icon = pick("ui_g_friend", "ui_lobby_icon_friends"),
		IconSize = 44,
	})
	UiBuild.setText(friends, "UI.Party.InviteFriends")
	local quickJoin = kit.soft(panel, "QuickJoinButton", "Blue", 630, 840, 370, 92, 30, {
		Icon = pick("ui_g_bolt", "ui_lobby_icon_quickjoin"),
		IconSize = 44,
	})
	UiBuild.setText(quickJoin, "UI.Party.QuickJoin")
	local leave = kit.soft(panel, "LeaveButton", "Red", LIST_X, 840, LIST_W, 92, 30, {
		Icon = pick("ui_g_exit", "ui_lobby_icon_leave"),
		IconSize = 42,
	})
	UiBuild.setText(leave, "UI.Party.Leave")
	local hint = kit.text(
		panel,
		"HintLabel",
		650,
		884,
		26,
		{ Align = "Left", Width = 660, Clean = true, Color = DesignKit.LILAC }
	)
	UiBuild.setText(hint, "UI.Party.FollowLeader")

	kit.follow(screen)
	return {
		Screen = base,
		Count = count,
		Toggle = toggle,
		Faces = faces,
		Cards = cards,
		ListTitle = listTitle,
		ListEmpty = listEmpty,
		Friends = friends,
		QuickJoin = quickJoin,
		Leave = leave,
		Hint = hint,
		Row = row,
		Rows = rows,
	}
end

-- Gelen davet: ekranın üstünde küçük kart, altında akan süre çizgisi. Kendi ekranındadır; başka pencere açıkken de görünür.
function PartyView.buildPopup(screen: ScreenGui): Popup
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local kit = DesignKit.new()
	local group = kit.group(screen, "InviteGroup", "Center", 590, 112, at(665, 84, 1), at(262.7, 14, 0.54))
	local popup = frame(group, "InvitePopupFrame", 0, 0, 590, 112)
	popup.BackgroundColor3 = DesignKit.SLATE
	popup.BackgroundTransparency = 0.08
	popup.Active = true
	popup.Visible = false
	make("UICorner", { CornerRadius = UDim.new(0, 26) }, popup)
	local _, picture = face(kit, popup, "FaceFrame", "Blue", 16, 16, 72)
	local name = kit.text(popup, "NameLabel", 108, 36, 28, { Align = "Left", Width = 296, Clean = true })
	local label = kit.text(
		popup,
		"InviteLabel",
		108,
		68,
		18.5,
		{ Align = "Left", Width = 296, Clean = true, Color = DesignKit.LILAC }
	)
	UiBuild.setText(label, "UI.Party.InvitedYou")
	local accept = kit.soft(popup, "AcceptButton", "Green", 418, 16, 72, 72, 20, { Icon = "ui_g_check", IconSize = 34 })
	local decline = kit.soft(popup, "DeclineButton", "Red", 502, 16, 72, 72, 20, { Icon = "ui_g_close", IconSize = 28 })
	for _, button in { accept, decline } do
		-- Yazısız düğme: simge tam ortada dursun.
		(UiBuild.find(button, "TitleLabel") :: TextLabel).Visible = false
	end
	local track = frame(popup, "TrackFrame", 22, 100, 546, 5)
	track.BackgroundColor3 = WHITE
	track.BackgroundTransparency = 0.86
	make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, track)
	local time = make("Frame", {
		Name = "TimeFrame",
		BackgroundColor3 = DesignKit.ACTIVE,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
	}, track) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, time)
	kit.follow(screen)
	return {
		Frame = popup,
		Picture = picture,
		Name = name,
		Text = label,
		Accept = accept,
		Decline = decline,
		Time = time,
	}
end

return PartyView
